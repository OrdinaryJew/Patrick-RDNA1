// Windows PowerShell 5.1. Only read the current Patrick run's telemetry.
// Never start timing on a slow loading frame, CPU wait or shader compiler.
using System;
using System.Globalization;
using System.IO;
using System.Text;

namespace Patrick.Test19
{
    public sealed class ProfileWindow : IDisposable
    {
        private static readonly CultureInfo Inv = CultureInfo.InvariantCulture;
        private readonly string path;
        private FileStream input;
        private readonly byte[] buffer = new byte[32768];
        private string pending = "";
        private int utc = -1, draws = -1, present = -1, take;
        private long lastDraws, lastPresent, lastMs, candidate;
        private int consecutive;
        public long TriggerMs { get; private set; }

        public ProfileWindow(string file) { path = file; }

        // Require five individual successful presents. Recover the UTC of
        // the first one after confirming sustained indexed geometry.
        private void Row(string line)
        {
            if (take == 0)
            {
                string[] header = line.TrimEnd('\r').Split(',');
                utc = Array.IndexOf(header, "utc_ms");
                draws = Array.IndexOf(header, "mesh_indexed_draws_total");
                present = Array.IndexOf(header, "native_present_ok_total");
                if (utc < 0 || draws < 0 || present < 0) throw new InvalidDataException("Unsupported native frame columns.");
                take = Math.Max(utc, Math.Max(draws, present)) + 2;
                return;
            }
            string[] fields = line.Split(new[] { ',' }, take);
            long now, indexed, frame;
            if (fields.Length < take - 1 || !long.TryParse(fields[utc], out now)
                || !long.TryParse(fields[draws], out indexed) || !long.TryParse(fields[present], out frame))
            {
                lastMs = 0;
                consecutive = 0;
                return;
            }
            if (lastMs > 0 && now > lastMs && now - lastMs <= 1000
                && frame == lastPresent + 1 && indexed - lastDraws >= 500)
            {
                if (consecutive++ == 0) candidate = now;
                if (consecutive >= 5) TriggerMs = candidate;
            }
            else consecutive = 0;
            lastMs = now;
            lastDraws = indexed;
            lastPresent = frame;
        }

        // Read each byte once. Leave partial rows in memory until newline.
        // The recorder limits work per tick so key polling stays responsive.
        public long Poll(bool drain)
        {
            if (TriggerMs > 0 || (input == null && !File.Exists(path))) return TriggerMs;
            if (input == null)
                input = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete);
            int left = 8;
            while (drain || left-- > 0)
            {
                int n = input.Read(buffer, 0, buffer.Length);
                if (n == 0) break;
                string text = pending + Encoding.ASCII.GetString(buffer, 0, n);
                int start = 0, end;
                while ((end = text.IndexOf('\n', start)) >= 0)
                {
                    Row(text.Substring(start, end - start));
                    if (TriggerMs > 0) return TriggerMs;
                    start = end + 1;
                }
                pending = text.Substring(start);
                if (pending.Length > 262144) throw new InvalidDataException("Unexpected native frame length.");
            }
            return TriggerMs;
        }

        public void Dispose()
        {
            if (input != null) input.Dispose();
            input = null;
        }

        // The continuous ADLX worker runs until game exit. If the checkpoint
        // starts later than 120 s after the trigger, slide the exported 300 s
        // so it still includes the full 180 s manual interval.
        public static long Start(long trigger, long manual, int seconds)
        {
            if (manual <= 0) return trigger;
            if (trigger <= 0 || trigger > manual) return manual;
            if (seconds <= 0 || seconds > 300) throw new ArgumentOutOfRangeException("seconds");
            return Math.Max(trigger, manual - (300L - seconds) * 1000L);
        }

        // Filter the original PresentMon file by the same QPC clock used by
        // the manual marker. Keep original field order and raw measurements.
        public static int ExportPresents(string source, string destination, long start, long hz, int ordinal, out long snapshotQpc)
        {
            // PresentMon and the AMD driver may count different swaps.
            // Expose a timing estimate only. Never claim actual alignment.
            int presents = 0;
            snapshotQpc = 0;
            if (hz <= 0) throw new InvalidDataException("Invalid QPC frequency");
            long stop = checked(start + 300L * hz);
            int count = 0;
            using (var input = new StreamReader(source))
            using (var output = new StreamWriter(destination, false, new UTF8Encoding(true)))
            {
                string header = input.ReadLine();
                if (String.IsNullOrEmpty(header)) throw new InvalidDataException("Empty PresentMon input");
                string[] cols = header.Split(',');
                int time = Array.IndexOf(cols,"TimeInQPC");
                int app = Array.IndexOf(cols,"Application");
                int interval = Array.IndexOf(cols,"MsBetweenPresents");
                if (Math.Min(time, Math.Min(app,interval)) < 0) throw new InvalidDataException("Missing PresentMon fields");
                int max = Math.Max(time,Math.Max(app,interval)) + 2;
                output.WriteLine(header);
                string line;
                while ((line = input.ReadLine()) != null)
                {
                    string[] fields = line.Split(new[] { ',' }, max);
                    long q;
                    double ms;
                    if (fields.Length < max-1 || !String.Equals(fields[app],"vodka.exe",StringComparison.OrdinalIgnoreCase)
                        || !long.TryParse(fields[time], NumberStyles.Integer, Inv, out q)) continue;
                    if (++presents == ordinal) snapshotQpc = q;
                    if (q < start || q >= stop
                        || !double.TryParse(fields[interval], NumberStyles.Float, Inv, out ms)
                        || !(ms > 0 && ms <= (q-start)*1000.0/hz)) continue;
                    output.WriteLine(line);
                    count++;
                }
            }
            return count;
        }
    }
}
