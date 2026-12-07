// SPDX-License-Identifier: MIT
// Android movie encoder: NDK MediaCodec (H.264 and AAC) and MediaMuxer (MP4).
// Pure NDK, no Java, no network. Input is NV12 (COLOR_FormatYUV420SemiPlanar).
#if defined(__ANDROID__)
#include "media_encoder.h"
#include "storage_singleton.h"

#include <fcntl.h>
#include <media/NdkMediaCodec.h>
#include <media/NdkMediaFormat.h>
#include <media/NdkMediaMuxer.h>
#include <unistd.h>

#include <algorithm>
#include <cstring>
#include <deque>
#include <vector>

namespace katoont {

namespace {
constexpr int kColorFormatYuv420SemiPlanar = 21;
constexpr int kAacLc = 2;
constexpr int64_t kTimeoutUs = 10000;

struct Sample {
	bool video;
	std::vector<uint8_t> data;
	AMediaCodecBufferInfo info;
};

class AndroidBackend : public Backend {
	AMediaCodec *vcodec = nullptr;
	AMediaCodec *acodec = nullptr;
	AMediaMuxer *muxer = nullptr;
	int fd = -1;
	int vtrack = -1, atrack = -1;
	bool started = false;
	bool vdone = false, adone = false;
	int w = 0, h = 0, fps = 30, rate = 48000, ch = 2;
	int64_t audio_samples = 0;
	std::vector<uint8_t> nv12;
	std::deque<Sample> pending;
	AMediaFormat *vfmt_out = nullptr, *afmt_out = nullptr;

	void release() {
		if (vcodec) { AMediaCodec_delete(vcodec); vcodec = nullptr; }
		if (acodec) { AMediaCodec_delete(acodec); acodec = nullptr; }
		if (muxer) { AMediaMuxer_delete(muxer); muxer = nullptr; }
		if (vfmt_out) { AMediaFormat_delete(vfmt_out); vfmt_out = nullptr; }
		if (afmt_out) { AMediaFormat_delete(afmt_out); afmt_out = nullptr; }
		if (fd >= 0) { close(fd); fd = -1; }
	}

	bool start_muxer_if_ready(std::string &err) {
		if (started || vtrack < 0 || atrack < 0) {
			return true;
		}
		if (AMediaMuxer_start(muxer) != AMEDIA_OK) {
			err = "Could not start the MP4 muxer.";
			return false;
		}
		started = true;
		while (!pending.empty()) {
			Sample &s = pending.front();
			AMediaMuxer_writeSampleData(muxer, s.video ? vtrack : atrack, s.data.data(), &s.info);
			pending.pop_front();
		}
		return true;
	}

	// Moves finished encoder output to the muxer. Returns false on error.
	bool drain(bool video, std::string &err) {
		AMediaCodec *c = video ? vcodec : acodec;
		bool &done = video ? vdone : adone;
		for (;;) {
			AMediaCodecBufferInfo info;
			ssize_t idx = AMediaCodec_dequeueOutputBuffer(c, &info, 0);
			if (idx == AMEDIACODEC_INFO_TRY_AGAIN_LATER) {
				return true;
			}
			if (idx == AMEDIACODEC_INFO_OUTPUT_FORMAT_CHANGED) {
				AMediaFormat *f = AMediaCodec_getOutputFormat(c);
				int t = AMediaMuxer_addTrack(muxer, f);
				AMediaFormat_delete(f);
				if (t < 0) {
					err = "Could not add a track to the MP4.";
					return false;
				}
				(video ? vtrack : atrack) = t;
				if (!start_muxer_if_ready(err)) {
					return false;
				}
				continue;
			}
			if (idx < 0) {
				continue; // buffers changed
			}
			size_t cap = 0;
			uint8_t *buf = AMediaCodec_getOutputBuffer(c, idx, &cap);
			bool config = (info.flags & AMEDIACODEC_BUFFER_FLAG_CODEC_CONFIG) != 0;
			if (buf && info.size > 0 && !config) {
				if (started) {
					AMediaMuxer_writeSampleData(muxer, video ? vtrack : atrack, buf + info.offset, &info);
				} else {
					Sample s;
					s.video = video;
					s.info = info;
					s.info.offset = 0;
					s.data.assign(buf + info.offset, buf + info.offset + info.size);
					pending.push_back(std::move(s));
				}
			}
			bool eos = (info.flags & AMEDIACODEC_BUFFER_FLAG_END_OF_STREAM) != 0;
			AMediaCodec_releaseOutputBuffer(c, idx, false);
			if (eos) {
				done = true;
				return true;
			}
		}
	}

	// Waits for an input buffer, draining output meanwhile so neither side blocks.
	ssize_t input_buffer(bool video, std::string &err) {
		AMediaCodec *c = video ? vcodec : acodec;
		for (int tries = 0; tries < 500; ++tries) {
			ssize_t i = AMediaCodec_dequeueInputBuffer(c, kTimeoutUs);
			if (i >= 0) {
				return i;
			}
			if (!drain(true, err) || !drain(false, err)) {
				return -1;
			}
		}
		err = "The encoder stopped accepting data.";
		return -1;
	}

	static uint8_t clamp8(int v) { return (uint8_t)(v < 0 ? 0 : (v > 255 ? 255 : v)); }

	void rgba_to_nv12(const uint8_t *p) {
		uint8_t *y = nv12.data();
		uint8_t *uv = y + (size_t)w * h;
		for (int j = 0; j < h; ++j) {
			const uint8_t *row = p + (size_t)j * w * 4;
			for (int i = 0; i < w; ++i) {
				int r = row[i * 4], g = row[i * 4 + 1], b = row[i * 4 + 2];
				y[(size_t)j * w + i] = clamp8(16 + ((47 * r + 157 * g + 16 * b + 128) >> 8));
			}
		}
		for (int j = 0; j < h; j += 2) {
			for (int i = 0; i < w; i += 2) {
				int r = 0, g = 0, b = 0;
				for (int dj = 0; dj < 2; ++dj) {
					for (int di = 0; di < 2; ++di) {
						const uint8_t *px = p + ((size_t)(j + dj) * w + (i + di)) * 4;
						r += px[0]; g += px[1]; b += px[2];
					}
				}
				r /= 4; g /= 4; b /= 4;
				size_t o = (size_t)(j / 2) * w + i;
				uv[o] = clamp8(128 + ((-26 * r - 87 * g + 112 * b + 128) >> 8));
				uv[o + 1] = clamp8(128 + ((112 * r - 102 * g - 10 * b + 128) >> 8));
			}
		}
	}

public:
	~AndroidBackend() override { release(); }

	bool begin(const char *path, int p_w, int p_h, int p_fps, int p_rate, int p_ch, int bitrate, std::string &err) override {
		w = p_w; h = p_h; fps = p_fps; rate = p_rate; ch = p_ch;
		nv12.resize((size_t)w * h * 3 / 2);
		fd = open(path, O_CREAT | O_RDWR | O_TRUNC, 0600);
		if (fd < 0) {
			err = "Could not create the movie file.";
			return false;
		}
		muxer = AMediaMuxer_new(fd, AMEDIAMUXER_OUTPUT_FORMAT_MPEG_4);
		vcodec = AMediaCodec_createEncoderByType("video/avc");
		acodec = AMediaCodec_createEncoderByType("audio/mp4a-latm");
		if (!muxer || !vcodec || !acodec) {
			err = "This device has no H.264 or AAC encoder.";
			return false;
		}
		AMediaFormat *vf = AMediaFormat_new();
		AMediaFormat_setString(vf, AMEDIAFORMAT_KEY_MIME, "video/avc");
		AMediaFormat_setInt32(vf, AMEDIAFORMAT_KEY_WIDTH, w);
		AMediaFormat_setInt32(vf, AMEDIAFORMAT_KEY_HEIGHT, h);
		AMediaFormat_setInt32(vf, AMEDIAFORMAT_KEY_COLOR_FORMAT, kColorFormatYuv420SemiPlanar);
		AMediaFormat_setInt32(vf, AMEDIAFORMAT_KEY_BIT_RATE, bitrate);
		AMediaFormat_setInt32(vf, AMEDIAFORMAT_KEY_FRAME_RATE, fps);
		AMediaFormat_setInt32(vf, AMEDIAFORMAT_KEY_I_FRAME_INTERVAL, 1);
		media_status_t s1 = AMediaCodec_configure(vcodec, vf, nullptr, nullptr, AMEDIACODEC_CONFIGURE_FLAG_ENCODE);
		AMediaFormat_delete(vf);
		AMediaFormat *af = AMediaFormat_new();
		AMediaFormat_setString(af, AMEDIAFORMAT_KEY_MIME, "audio/mp4a-latm");
		AMediaFormat_setInt32(af, AMEDIAFORMAT_KEY_SAMPLE_RATE, rate);
		AMediaFormat_setInt32(af, AMEDIAFORMAT_KEY_CHANNEL_COUNT, ch);
		AMediaFormat_setInt32(af, AMEDIAFORMAT_KEY_BIT_RATE, 128000);
		AMediaFormat_setInt32(af, AMEDIAFORMAT_KEY_AAC_PROFILE, kAacLc);
		AMediaFormat_setInt32(af, AMEDIAFORMAT_KEY_MAX_INPUT_SIZE, 16384);
		media_status_t s2 = AMediaCodec_configure(acodec, af, nullptr, nullptr, AMEDIACODEC_CONFIGURE_FLAG_ENCODE);
		AMediaFormat_delete(af);
		if (s1 != AMEDIA_OK || s2 != AMEDIA_OK) {
			err = "The device encoder rejected the movie settings.";
			return false;
		}
		if (AMediaCodec_start(vcodec) != AMEDIA_OK || AMediaCodec_start(acodec) != AMEDIA_OK) {
			err = "Could not start the device encoder.";
			return false;
		}
		return true;
	}

	bool add_audio(const uint8_t *pcm, size_t bytes, int64_t first_sample, std::string &err) override {
		(void)first_sample;
		size_t off = 0;
		while (off < bytes) {
			ssize_t i = input_buffer(false, err);
			if (i < 0) {
				return false;
			}
			size_t cap = 0;
			uint8_t *buf = AMediaCodec_getInputBuffer(acodec, i, &cap);
			size_t n = std::min(bytes - off, std::min(cap, (size_t)8192));
			n -= n % (2 * ch);
			std::memcpy(buf, pcm + off, n);
			int64_t pts = audio_samples * 1000000LL / rate;
			AMediaCodec_queueInputBuffer(acodec, i, 0, n, pts, 0);
			audio_samples += n / (2 * ch);
			off += n;
		}
		return drain(false, err);
	}

	bool add_frame(const uint8_t *rgba, int64_t index, std::string &err) override {
		ssize_t i = input_buffer(true, err);
		if (i < 0) {
			return false;
		}
		size_t cap = 0;
		uint8_t *buf = AMediaCodec_getInputBuffer(vcodec, i, &cap);
		if (cap < nv12.size()) {
			err = "The encoder input buffer is too small for this movie size.";
			return false;
		}
		rgba_to_nv12(rgba);
		std::memcpy(buf, nv12.data(), nv12.size());
		AMediaCodec_queueInputBuffer(vcodec, i, 0, nv12.size(), index * 1000000LL / fps, 0);
		return drain(true, err);
	}

	bool finish(std::string &err) override {
		for (bool video : {true, false}) {
			ssize_t i = input_buffer(video, err);
			if (i < 0) {
				return false;
			}
			AMediaCodec_queueInputBuffer(video ? vcodec : acodec, i, 0, 0, 0, AMEDIACODEC_BUFFER_FLAG_END_OF_STREAM);
		}
		for (int tries = 0; tries < 1000 && !(vdone && adone); ++tries) {
			if (!drain(true, err) || !drain(false, err)) {
				return false;
			}
			usleep(5000);
		}
		if (!(vdone && adone) || !started) {
			err = "The encoder did not finish the movie.";
			return false;
		}
		AMediaMuxer_stop(muxer);
		release();
		return true;
	}

	void cancel() override { release(); }
};
} // namespace

std::unique_ptr<Backend> make_backend() { return std::make_unique<AndroidBackend>(); }

// Backup is disabled app-wide by android:allowBackup="false" in the export
// preset (checked in CI by tools/check_android_permissions.sh), and projects
// live in app-private storage, so every path is excluded.
bool platform_exclude_from_backup(const char *) { return true; }
bool platform_is_excluded_from_backup(const char *) { return true; }

} // namespace katoont
#endif
