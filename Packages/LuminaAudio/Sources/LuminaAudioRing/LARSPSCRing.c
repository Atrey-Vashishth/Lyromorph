#include "include/LARSPSCRing.h"
#include <stdatomic.h>
#include <stdlib.h>
#include <string.h>

struct LARSPSCRing {
    float *storage;
    size_t capacity;
    _Atomic uint64_t readIndex;
    _Atomic uint64_t writeIndex;
};

LARSPSCRing *LARSPSCRingCreate(size_t frameCapacity) {
    if (frameCapacity == 0 || (frameCapacity & (frameCapacity - 1)) != 0) { return NULL; }
    LARSPSCRing *ring = (LARSPSCRing *)calloc(1, sizeof(LARSPSCRing));
    if (!ring) { return NULL; }
    ring->storage = (float *)calloc(frameCapacity, sizeof(float));
    if (!ring->storage) {
        free(ring);
        return NULL;
    }
    ring->capacity = frameCapacity;
    atomic_init(&ring->readIndex, 0);
    atomic_init(&ring->writeIndex, 0);
    return ring;
}

void LARSPSCRingDestroy(LARSPSCRing *ring) {
    if (!ring) { return; }
    free(ring->storage);
    free(ring);
}

static size_t WriteSamples(LARSPSCRing *ring, const float *source, size_t frameCount, size_t channels, const float *right) {
    uint64_t write = atomic_load_explicit(&ring->writeIndex, memory_order_relaxed);
    uint64_t read = atomic_load_explicit(&ring->readIndex, memory_order_acquire);
    uint64_t used = write - read;
    size_t freeFrames = used < ring->capacity ? ring->capacity - (size_t)used : 0;
    if (frameCount > freeFrames) { frameCount = freeFrames; }
    if (frameCount == 0) { return 0; }

    size_t offset = (size_t)(write & (uint64_t)(ring->capacity - 1));
    size_t firstCount = frameCount;
    if (offset + firstCount > ring->capacity) { firstCount = ring->capacity - offset; }
    for (size_t index = 0; index < firstCount; ++index) {
        float value = source[index * channels];
        if (channels == 2) { value = (value + source[index * 2 + 1]) * 0.5f; }
        if (right) { value = (value + right[index]) * 0.5f; }
        ring->storage[offset + index] = value;
    }
    size_t remaining = frameCount - firstCount;
    for (size_t index = 0; index < remaining; ++index) {
        size_t sourceIndex = firstCount + index;
        float value = source[sourceIndex * channels];
        if (channels == 2) { value = (value + source[sourceIndex * 2 + 1]) * 0.5f; }
        if (right) { value = (value + right[sourceIndex]) * 0.5f; }
        ring->storage[index] = value;
    }
    atomic_store_explicit(&ring->writeIndex, write + (uint64_t)frameCount, memory_order_release);
    return frameCount;
}

size_t LARSPSCRingWrite(LARSPSCRing *ring, const float *source, size_t frameCount) {
    return WriteSamples(ring, source, frameCount, 1, NULL);
}

size_t LARSPSCRingWriteInterleaved(LARSPSCRing *ring, const float *source, size_t frameCount, size_t channelCount) {
    if (channelCount == 0) { return 0; }
    return WriteSamples(ring, source, frameCount, channelCount, NULL);
}

size_t LARSPSCRingWritePlanarStereo(LARSPSCRing *ring, const float *left, const float *right, size_t frameCount) {
    return WriteSamples(ring, left, frameCount, 1, right);
}

size_t LARSPSCRingRead(LARSPSCRing *ring, float *destination, size_t frameCount) {
    uint64_t read = atomic_load_explicit(&ring->readIndex, memory_order_relaxed);
    uint64_t write = atomic_load_explicit(&ring->writeIndex, memory_order_acquire);
    uint64_t available = write - read;
    if (frameCount > available) { frameCount = (size_t)available; }
    if (frameCount == 0) { return 0; }

    size_t offset = (size_t)(read & (uint64_t)(ring->capacity - 1));
    size_t firstCount = frameCount;
    if (offset + firstCount > ring->capacity) { firstCount = ring->capacity - offset; }
    memcpy(destination, ring->storage + offset, firstCount * sizeof(float));
    size_t remaining = frameCount - firstCount;
    if (remaining > 0) { memcpy(destination + firstCount, ring->storage, remaining * sizeof(float)); }
    atomic_store_explicit(&ring->readIndex, read + (uint64_t)frameCount, memory_order_release);
    return frameCount;
}

size_t LARSPSCRingAvailableFrames(const LARSPSCRing *ring) {
    uint64_t read = atomic_load_explicit(&ring->readIndex, memory_order_acquire);
    uint64_t write = atomic_load_explicit(&ring->writeIndex, memory_order_acquire);
    return (size_t)(write - read);
}
