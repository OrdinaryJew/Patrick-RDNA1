namespace PatrickLauncher.Wpf.Models;

/// <summary>
/// The documented run-103 environment from the bundled Victory repository.
/// Do not add experimental switches here without validating their behavior.
/// </summary>
public static class VictoryRunSettings
{
    public static IReadOnlyDictionary<string, string> DocumentedEnvironment { get; }
        = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase)
        {
            ["VICTORY_TEXTURE_NO_WAIT"] = "1",
            ["VICTORY_RELAY"] = "2",
            ["VICTORY_JOIN_COPIES"] = "1",
            ["VICTORY_ASYNC_SUBMIT"] = "1",
            ["VICTORY_QUEUE2"] = "1",
            ["VICTORY_INDIRECT_WINDOW"] = "1",
            ["VICTORY_COPY_PLAIN"] = "1",
            ["VICTORY_LEVELS_ON_DEMAND"] = "1",
            ["VICTORY_MERGE_GAP"] = "64",
            ["VICTORY_MERGE_RUNS"] = "4096",
            ["VICTORY_STAGING_POOL"] = "0",
            ["VICTORY_JOIN_PARTS"] = "1",
            ["VICTORY_BACK_OWN_VIEW"] = "1",
            ["VICTORY_INDIRECT_GATHER"] = "1",
            ["VICTORY_CARD_REHASH_RUNS"] = "1",
            ["VICTORY_CARD_BUFFERS_MIN_KB"] = "64",
            ["VICTORY_CARD_BUFFERS_MB"] = "1280",
            ["VICTORY_CARD_HASH_LEN"] = "1",
            ["VICTORY_BACK_PRIVATE"] = "1",
            ["VICTORY_ABSENT_KEEP"] = "1",
            ["VICTORY_CARD_HASH_WIDE"] = "1",
            ["VICTORY_CARD_CHANGED_LIST"] = "1",
            ["VICTORY_HEAP_PASS_EVERY"] = "1",
            ["VICTORY_LOOKUP_CACHE"] = "1",
            ["VICTORY_HEAP_SYNC_CUT"] = "1",
            ["VICTORY_UPSCALER"] = "plain",
            ["VICTORY_IDLE_LISTS"] = "32",
            ["VICTORY_FRAME_LOG"] = "1",
            ["VICTORY_LOG"] = "warn,victory_gpu::host=info"
        };
}
