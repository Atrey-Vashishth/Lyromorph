#ifndef LARSPSCRing_h
#define LARSPSCRing_h

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct LARSPSCRing LARSPSCRing;

LARSPSCRing * _Nullable LARSPSCRingCreate(size_t frameCapacity);
void LARSPSCRingDestroy(LARSPSCRing * _Nullable ring);
size_t LARSPSCRingWrite(LARSPSCRing * _Nonnull ring, const float * _Nonnull source, size_t frameCount);
size_t LARSPSCRingWriteInterleaved(LARSPSCRing * _Nonnull ring, const float * _Nonnull source, size_t frameCount, size_t channelCount);
size_t LARSPSCRingWritePlanarStereo(LARSPSCRing * _Nonnull ring, const float * _Nonnull left, const float * _Nonnull right, size_t frameCount);
size_t LARSPSCRingRead(LARSPSCRing * _Nonnull ring, float * _Nonnull destination, size_t frameCount);
size_t LARSPSCRingAvailableFrames(const LARSPSCRing * _Nonnull ring);

#ifdef __cplusplus
}
#endif
#endif
