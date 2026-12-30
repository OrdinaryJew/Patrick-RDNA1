// Patrick Test 63, retained from Test 11. Read-only ADLX sampling. No injection or driver configuration.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <fstream>
#include <string>
#include <cmath>
#include "ADLX.h"
#include "IPerformanceMonitoring.h"
using namespace adlx;

static ULONGLONG utcMs() {
    FILETIME t;
    GetSystemTimePreciseAsFileTime(&t);
    return ((ULONGLONG(t.dwHighDateTime) << 32) | t.dwLowDateTime) / 10000 - 11644473600000ULL;
}

static int sample(IADLXSystem* system, HANDLE parent) {
    IADLXGPUListPtr devices;
    IADLXPerformanceMonitoringServicesPtr service;
    if (!ADLX_SUCCEEDED(system->GetGPUs(&devices)) || !devices || !devices->Size() ||
        !ADLX_SUCCEEDED(system->GetPerformanceMonitoringServices(&service)) || !service) return 5;
    std::ofstream out("amd-adlx.csv");
    if (!out) return 6;
    out << "UtcMs,Adapter,BusyPct,CoreMHz,MemoryMHz,EdgeC,HotspotC,PowerW,FanRPM,VramMB" << std::endl;
    unsigned samples = 0;
    for (unsigned n = 0; n < 14400 && WaitForSingleObject(parent, 0) == WAIT_TIMEOUT; ++n) {
        if (GetFileAttributesW(L"capture-stop.txt") != INVALID_FILE_ATTRIBUTES) break;
        for (adlx_uint i = 0; i < devices->Size(); ++i) {
            IADLXGPUPtr gpu;
            IADLXGPUMetricsPtr m;
            if (!ADLX_SUCCEEDED(devices->At(i, &gpu)) || !gpu ||
                !ADLX_SUCCEEDED(service->GetCurrentGPUMetrics(gpu, &m)) || !m) continue;
            out << utcMs() << ',' << i;
            // A missing sensor is blank. Zero can be a real measurement.
#define FIELD(method, type) do { type v{}; out << ','; if (ADLX_SUCCEEDED(m->method(&v)) && std::isfinite(double(v))) out << v; } while (0)
            FIELD(GPUUsage, adlx_double);
            FIELD(GPUClockSpeed, adlx_int);
            FIELD(GPUVRAMClockSpeed, adlx_int);
            FIELD(GPUTemperature, adlx_double);
            FIELD(GPUHotspotTemperature, adlx_double);
            FIELD(GPUPower, adlx_double);
            FIELD(GPUFanSpeed, adlx_int);
            FIELD(GPUVRAM, adlx_int);
#undef FIELD
            out << std::endl;
            ++samples;
        }
        if (!out || WaitForSingleObject(parent, 1000) != WAIT_TIMEOUT) break;
    }
    return samples ? 0 : 7;
}

int main(int argc, char** argv) {
    if (argc != 2) return 1;
    if (std::string(argv[1]) == "--self-test") return utcMs() > 1000000000000ULL ? 0 : 1;
    HANDLE parent = OpenProcess(SYNCHRONIZE, FALSE, strtoul(argv[1], nullptr, 10));
    if (!parent) return 2;
    HMODULE lib = LoadLibraryExW(ADLX_DLL_NAMEW, nullptr, LOAD_LIBRARY_SEARCH_SYSTEM32);
    if (!lib) return 3;
    auto init = reinterpret_cast<ADLXInitialize_Fn>(GetProcAddress(lib, ADLX_INIT_FUNCTION_NAME));
    auto end = reinterpret_cast<ADLXTerminate_Fn>(GetProcAddress(lib, ADLX_TERMINATE_FUNCTION_NAME));
    IADLXSystem* system = nullptr;
    if (!init || !end || !ADLX_SUCCEEDED(init(ADLX_FULL_VERSION, &system)) || !system) return 4;
    const int status = sample(system, parent);
    end();
    FreeLibrary(lib);
    CloseHandle(parent);
    return status;
}
