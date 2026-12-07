// SPDX-License-Identifier: MIT
// KaToonTMedia: writes an H.264 and AAC MP4 from RGBA frames and PCM audio.
// Same GDScript API on iOS (AVAssetWriter) and Android (MediaCodec and
// MediaMuxer). No networking, no third-party code (KAT-003 s13).
#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/string.hpp>
#include <cstdint>
#include <memory>
#include <string>

namespace katoont {

// Platform back end. Frames are tightly packed RGBA8, top row first.
class Backend {
public:
	virtual ~Backend() = default;
	virtual bool begin(const char *path, int w, int h, int fps, int sample_rate, int channels, int bitrate, std::string &err) = 0;
	// Interleaved signed 16-bit PCM for the frame period; may be empty.
	virtual bool add_audio(const uint8_t *pcm, size_t bytes, int64_t first_sample, std::string &err) = 0;
	virtual bool add_frame(const uint8_t *rgba, int64_t index, std::string &err) = 0;
	virtual bool finish(std::string &err) = 0;
	virtual void cancel() = 0;
};

std::unique_ptr<Backend> make_backend();

class KaToonTMedia : public godot::RefCounted {
	GDCLASS(KaToonTMedia, godot::RefCounted)

	std::unique_ptr<Backend> backend;
	godot::PackedByteArray audio;
	int64_t audio_fed = 0; // sample frames already handed to the encoder
	int fps = 30;
	int sample_rate = 48000;
	int channels = 2;
	godot::String error;

	bool fail(const std::string &err);

protected:
	static void _bind_methods();

public:
	bool begin(const godot::String &path, int w, int h, int fps, int sample_rate, int channels, int bitrate);
	bool push_audio(const godot::PackedByteArray &pcm16);
	bool push_video_frame(const godot::PackedByteArray &rgba, int64_t index);
	bool finish();
	void cancel();
	godot::String last_error() const { return error; }
	static bool supported();
	bool is_supported() const { return supported(); }
};

} // namespace katoont
