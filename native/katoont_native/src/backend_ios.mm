// SPDX-License-Identifier: MIT
// iOS movie encoder: AVAssetWriter (H.264 and AAC into MP4) and backup
// exclusion through NSURLIsExcludedFromBackupKey. No network APIs.
#if defined(__APPLE__)
#include "media_encoder.h"
#include "storage_singleton.h"

#import <AVFoundation/AVFoundation.h>
#import <CoreMedia/CoreMedia.h>
#import <CoreVideo/CoreVideo.h>
#import <Foundation/Foundation.h>

#include <cstring>
#include <unistd.h>

namespace katoont {

namespace {
class IosBackend : public Backend {
	AVAssetWriter *writer = nil;
	AVAssetWriterInput *vin = nil;
	AVAssetWriterInput *ain = nil;
	AVAssetWriterInputPixelBufferAdaptor *adaptor = nil;
	int w = 0, h = 0, fps = 30, rate = 48000, ch = 2;
	int64_t audio_samples = 0;

	static bool wait_ready(AVAssetWriterInput *in) {
		for (int i = 0; i < 4000 && !in.readyForMoreMediaData; ++i) {
			usleep(2500);
		}
		return in.readyForMoreMediaData;
	}

	bool writer_ok(std::string &err) {
		if (writer.status == AVAssetWriterStatusFailed) {
			err = std::string("AVAssetWriter failed: ") + (writer.error.localizedDescription.UTF8String ?: "unknown");
			return false;
		}
		return true;
	}

public:
	bool begin(const char *path, int p_w, int p_h, int p_fps, int p_rate, int p_ch, int bitrate, std::string &err) override {
		w = p_w; h = p_h; fps = p_fps; rate = p_rate; ch = p_ch;
		NSURL *url = [NSURL fileURLWithPath:[NSString stringWithUTF8String:path]];
		[[NSFileManager defaultManager] removeItemAtURL:url error:nil];
		NSError *e = nil;
		writer = [[AVAssetWriter alloc] initWithURL:url fileType:AVFileTypeMPEG4 error:&e];
		if (!writer) {
			err = "Could not create the movie file.";
			return false;
		}
		NSDictionary *vs = @{
			AVVideoCodecKey : AVVideoCodecTypeH264,
			AVVideoWidthKey : @(w),
			AVVideoHeightKey : @(h),
			AVVideoCompressionPropertiesKey : @{
				AVVideoAverageBitRateKey : @(bitrate),
				AVVideoProfileLevelKey : AVVideoProfileLevelH264HighAutoLevel,
				AVVideoMaxKeyFrameIntervalKey : @(fps),
			},
		};
		vin = [AVAssetWriterInput assetWriterInputWithMediaType:AVMediaTypeVideo outputSettings:vs];
		vin.expectsMediaDataInRealTime = NO;
		adaptor = [AVAssetWriterInputPixelBufferAdaptor assetWriterInputPixelBufferAdaptorWithAssetWriterInput:vin
		                                                                           sourcePixelBufferAttributes:@{
			(id)kCVPixelBufferPixelFormatTypeKey : @(kCVPixelFormatType_32BGRA),
			(id)kCVPixelBufferWidthKey : @(w),
			(id)kCVPixelBufferHeightKey : @(h),
		}];
		NSDictionary *as = @{
			AVFormatIDKey : @(kAudioFormatMPEG4AAC),
			AVSampleRateKey : @(rate),
			AVNumberOfChannelsKey : @(ch),
			AVEncoderBitRateKey : @(128000),
		};
		ain = [AVAssetWriterInput assetWriterInputWithMediaType:AVMediaTypeAudio outputSettings:as];
		ain.expectsMediaDataInRealTime = NO;
		if (![writer canAddInput:vin] || ![writer canAddInput:ain]) {
			err = "The device encoder rejected the movie settings.";
			return false;
		}
		[writer addInput:vin];
		[writer addInput:ain];
		if (![writer startWriting]) {
			return writer_ok(err) && (err = "Could not start writing the movie.", false);
		}
		[writer startSessionAtSourceTime:kCMTimeZero];
		return true;
	}

	bool add_audio(const uint8_t *pcm, size_t bytes, int64_t first_sample, std::string &err) override {
		if (bytes == 0) {
			return true;
		}
		if (!wait_ready(ain)) {
			err = "The audio encoder stopped accepting data.";
			return false;
		}
		const size_t frame_bytes = 2 * ch;
		const CMItemCount n = (CMItemCount)(bytes / frame_bytes);
		AudioStreamBasicDescription asbd = {};
		asbd.mSampleRate = rate;
		asbd.mFormatID = kAudioFormatLinearPCM;
		asbd.mFormatFlags = kAudioFormatFlagIsSignedInteger | kAudioFormatFlagIsPacked;
		asbd.mBytesPerPacket = (UInt32)frame_bytes;
		asbd.mFramesPerPacket = 1;
		asbd.mBytesPerFrame = (UInt32)frame_bytes;
		asbd.mChannelsPerFrame = (UInt32)ch;
		asbd.mBitsPerChannel = 16;
		CMAudioFormatDescriptionRef fmt = nullptr;
		if (CMAudioFormatDescriptionCreate(kCFAllocatorDefault, &asbd, 0, nullptr, 0, nullptr, nullptr, &fmt) != noErr) {
			err = "Could not describe the audio.";
			return false;
		}
		CMBlockBufferRef block = nullptr;
		OSStatus st = CMBlockBufferCreateWithMemoryBlock(kCFAllocatorDefault, nullptr, bytes, kCFAllocatorDefault, nullptr, 0, bytes, kCMBlockBufferAssureMemoryNowFlag, &block);
		if (st == noErr) {
			st = CMBlockBufferReplaceDataBytes(pcm, block, 0, bytes);
		}
		CMSampleBufferRef sb = nullptr;
		if (st == noErr) {
			CMTime pts = CMTimeMake(first_sample, rate);
			st = CMAudioSampleBufferCreateReadyWithPacketDescriptions(kCFAllocatorDefault, block, fmt, n, pts, nullptr, &sb);
		}
		bool ok = st == noErr && [ain appendSampleBuffer:sb];
		if (sb) CFRelease(sb);
		if (block) CFRelease(block);
		CFRelease(fmt);
		if (!ok) {
			return writer_ok(err) && (err = "Could not add audio to the movie.", false);
		}
		audio_samples = first_sample + n;
		return true;
	}

	bool add_frame(const uint8_t *rgba, int64_t index, std::string &err) override {
		if (!wait_ready(vin)) {
			err = "The video encoder stopped accepting data.";
			return false;
		}
		CVPixelBufferRef pb = nullptr;
		if (CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, adaptor.pixelBufferPool, &pb) != kCVReturnSuccess) {
			err = "Could not allocate a video frame.";
			return false;
		}
		CVPixelBufferLockBaseAddress(pb, 0);
		uint8_t *dst = (uint8_t *)CVPixelBufferGetBaseAddress(pb);
		size_t stride = CVPixelBufferGetBytesPerRow(pb);
		for (int y = 0; y < h; ++y) {
			const uint8_t *s = rgba + (size_t)y * w * 4;
			uint8_t *d = dst + y * stride;
			for (int x = 0; x < w; ++x) { // RGBA to BGRA
				d[x * 4 + 0] = s[x * 4 + 2];
				d[x * 4 + 1] = s[x * 4 + 1];
				d[x * 4 + 2] = s[x * 4 + 0];
				d[x * 4 + 3] = 255;
			}
		}
		CVPixelBufferUnlockBaseAddress(pb, 0);
		BOOL ok = [adaptor appendPixelBuffer:pb withPresentationTime:CMTimeMake(index, fps)];
		CVPixelBufferRelease(pb);
		if (!ok) {
			return writer_ok(err) && (err = "Could not add a frame to the movie.", false);
		}
		return true;
	}

	bool finish(std::string &err) override {
		[vin markAsFinished];
		[ain markAsFinished];
		dispatch_semaphore_t done = dispatch_semaphore_create(0);
		[writer finishWritingWithCompletionHandler:^{
			dispatch_semaphore_signal(done);
		}];
		dispatch_semaphore_wait(done, dispatch_time(DISPATCH_TIME_NOW, 60 * NSEC_PER_SEC));
		if (writer.status != AVAssetWriterStatusCompleted) {
			return writer_ok(err) && (err = "The movie did not finish.", false);
		}
		return true;
	}

	void cancel() override {
		if (writer && writer.status == AVAssetWriterStatusWriting) {
			[writer cancelWriting];
		}
	}
};
} // namespace

std::unique_ptr<Backend> make_backend() { return std::make_unique<IosBackend>(); }

bool platform_exclude_from_backup(const char *path) {
	@autoreleasepool {
		NSURL *url = [NSURL fileURLWithPath:[NSString stringWithUTF8String:path]];
		NSError *e = nil;
		if (![url setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:&e]) {
			return false;
		}
		return platform_is_excluded_from_backup(path);
	}
}

bool platform_is_excluded_from_backup(const char *path) {
	@autoreleasepool {
		NSURL *url = [NSURL fileURLWithPath:[NSString stringWithUTF8String:path]];
		NSNumber *v = nil;
		[url getResourceValue:&v forKey:NSURLIsExcludedFromBackupKey error:nil];
		return v.boolValue;
	}
}

} // namespace katoont
#endif
