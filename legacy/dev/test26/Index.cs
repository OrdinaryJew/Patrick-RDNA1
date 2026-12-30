using System;
using System.IO;

namespace Patrick.Test26 {
    // Private derived file. Each row corresponds to the same numbered
    // active24.bin record. No original vertices or GPU addresses are saved.
    public static class Index {
        const int Size = 768;
        static int Read32(byte[] src, int at) { return BitConverter.ToInt32(src, at); }
        static void Require(bool ok) { if (!ok) throw new InvalidDataException("Invalid geometry record for PC index conversion."); }

        public static void Write(string input, string output, int rows) {
            Require(BitConverter.IsLittleEndian && rows >= 0 && rows <= 65536);
            Require(new FileInfo(input).Length <= (64 << 20));
            byte[] src = File.ReadAllBytes(input);
            int at = 0;
            byte[] page = new byte[Size];
            using (var file = new FileStream(output, FileMode.CreateNew, FileAccess.Write, FileShare.None, 65536)) {
                for (int row = 0; row < rows; ++row) {
                    Require(at <= src.Length - 64);
                    bool compact = src[at+3] == 'T';
                    Require(src[at]=='P' && src[at+1]=='2' && src[at+2]=='4' && (compact || src[at+3]=='G'));
                    int length = Read32(src, at+4), vertices = Read32(src, at+8), key = Read32(src, at+20);
                    Require(vertices >= 1 && vertices <= 128 && (compact ? length==384 && key==0 :
                        length>=512 && length<=32768 && key>=0 && key<=2048));
                    int body = at + 64 + key, end = body + length + (compact ? 0 : Size);
                    Require(end <= src.Length);
                    ulong sum = 14695981039346656037UL;
                    for (int i=at; i<end; ++i) {
                        if (i < at+56 || i >= at+64) sum = unchecked((sum ^ src[i]) * 1099511628211UL);
                    }
                    Require(sum == BitConverter.ToUInt64(src,at+56));
                    if (compact) {
                        for (int i=0; i<384; ++i) {
                            page[i*2] = src[body+i];
                            page[i*2+1] = 0;
                        }
                    } else Buffer.BlockCopy(src, end-Size, page, 0, Size);
                    for (int i=0; i<Size; i+=6) {
                        bool dropped = page[i]==0;
                        for (int j=i; j<i+6; j+=2)
                            Require(page[j+1]==0 && page[j]<=vertices && (page[j]==0)==dropped);
                    }
                    file.Write(page, 0, page.Length);
                    at = end;
                }
                Require(at == src.Length);
                file.Flush(true);
            }
        }
    }
}
