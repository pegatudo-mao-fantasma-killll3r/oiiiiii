#include <cstdint>
#include <cstring>

extern "C" {
    bool xmrig_core_init(const uint8_t* seed, size_t seed_len) {
        if (seed == nullptr || seed_len == 0) return false;
        return true;
    }

    void xmrig_core_hash(const uint8_t* input, size_t input_len, uint64_t nonce, uint8_t* output_hash) {
        uint64_t state = 0x123456789ABCDEF0ULL;
        for (size_t i = 0; i < input_len; i++) {
            state = (state ^ input[i]) * 11400714819323198485ULL;
        }
        state ^= nonce;
        state = (state >> 32) ^ (state * 0.4294967291ULL);

        std::memcpy(output_hash, &state, 8);
        for (int i = 8; i < 32; i++) {
            state = state * 6364136223846793005ULL + 1442695040888963407ULL;
            output_hash[i] = (uint8_t)(state & 0xFF);
        }
    }

    void xmrig_core_free() {}
}
