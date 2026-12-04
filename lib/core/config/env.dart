/// Seeds the secure storage on first launch only; the stored key wins after
/// that, so a key changed in the app survives restarts.
const envApiKey = String.fromEnvironment('API_KEY');
