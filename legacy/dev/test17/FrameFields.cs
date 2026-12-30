// Windows PowerShell 5.1. Keep clock matching, threshold decisions and
// Export-Csv in one place in PeakFrames.ps1. These loops only copy fields.
using System;
using System.Collections;
using System.Collections.Generic;
using System.Globalization;
using System.Management.Automation;

namespace Patrick.Test17
{
    public sealed class FrameFields
    {
        readonly string[] pm, timings, totals, outputs;
        readonly bool[] required;

        public FrameFields(string[] pm, string[] timings, string[] counters, string[] prep)
        {
            this.pm = pm;
            this.timings = timings;
            totals = new string[counters.Length];
            outputs = new string[counters.Length];
            required = new bool[counters.Length];
            for (int i = 0; i < counters.Length; ++i)
            {
                string name = counters[i];
                totals[i] = name + "_total";
                outputs[i] = name + "_delta";
                required[i] = Array.IndexOf(prep, name) >= 0;
            }
        }

        private static string Field(PSObject row, string name)
        {
            var property = row.Properties[name];
            return property == null ? null : property.Value as string;
        }

        private static bool Digits(string value)
        {
            if (String.IsNullOrEmpty(value)) return false;
            foreach (char c in value) if (c < '0' || c > '9') return false;
            return true;
        }

        private static bool Counter(string text, out long value)
        {
            value = 0;
            return text != null && text.Length <= 18 && Digits(text) &&
                Int64.TryParse(text, NumberStyles.None, CultureInfo.InvariantCulture, out value);
        }

        public void Fill(IDictionary entry, PSObject present, PSObject before, PSObject current)
        {
            foreach (string name in pm)
            {
                double ms;
                string text = Field(present, name);
                bool valid = Double.TryParse(text, NumberStyles.Float, CultureInfo.InvariantCulture, out ms)
                    && ms >= 0 && !Double.IsInfinity(ms) && !Double.IsNaN(ms);
                // Read-PatrickMilliseconds returns an empty pipeline on invalid
                // samples. Export-Csv writes that as a quoted empty string.
                // Absent native counters below remain distinct null fields.
                entry[name] = valid ? (object)ms : String.Empty;
            }
            bool aligned = before != null && current != null;
            foreach (string name in timings)
            {
                string text = aligned ? Field(current, name) : null;
                entry[name] = Digits(text) ? text : null;
            }
            bool complete = true;
            for (int i = 0; i < totals.Length; ++i)
            {
                long a, b;
                if (aligned && Counter(Field(before, totals[i]), out a) &&
                    Counter(Field(current, totals[i]), out b) && b >= a)
                {
                    entry[outputs[i]] = b - a;
                }
                else
                {
                    entry[outputs[i]] = null;
                    if (required[i]) complete = false;
                }
            }
            if (aligned) entry["PrepComplete"] = complete;
        }

        // Columns are fixed literal names. Avoid the per-cell wildcard and
        // expression setup in Select-Object. Stream one projected row at a time.
        public static IEnumerable<PSObject> Project(PSObject[] frames, string[] columns)
        {
            foreach (var frame in frames)
            {
                PSObject row = new PSObject();
                var properties = frame.Properties;
                foreach (var name in columns)
                {
                    var source = properties[name];
                    row.Properties.Add(new PSNoteProperty(name, source == null ? null : source.Value));
                }
                yield return row;
            }
        }
    }
}
