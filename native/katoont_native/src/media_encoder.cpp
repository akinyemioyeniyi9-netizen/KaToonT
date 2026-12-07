// SPDX-License-Identifier: MIT
#include "media_encoder.h"

#include <godot_cpp/core/class_db.hpp>

using namespace godot;

namespace katoont {

void KaToonTMedia::_bind_methods() {
	ClassDB::bind_method(D_METHOD("begin", "path", "width", "height", "fps", "sample_rate", "channels", "bitrate"), &KaToonTMedia::begin);
	ClassDB::bind_method(D_METHOD("push_audio", "pcm16"), &KaToonTMedia::push_audio);
	ClassDB::bind_method(D_METHOD("push_video_frame", "rgba", "index"), &KaToonTMedia::push_video_frame);
	ClassDB::bind_method(D_METHOD("finish"), &KaToonTMedia::finish);
	ClassDB::bind_method(D_METHOD("cancel"), &KaToonTMedia::cancel);
	ClassDB::bind_method(D_METHOD("last_error"), &KaToonTMedia::last_error);
	ClassDB::bind_method(D_METHOD("is_supported"), &KaToonTMedia::is_supported);
}

bool KaToonTMedia::fail(const std::string &err) {
	error = String::utf8(err.c_str());
	if (backend) {
		backend->cancel();
		backend.reset();
	}
	return false;
}

bool KaToonTMedia::begin(const String &path, int w, int h, int p_fps, int p_rate, int p_channels, int bitrate) {
	error = "";
	backend = make_backend();
	if (!backend) {
		error = "No movie encoder on this platform.";
		return false;
	}
	if (w <= 0 || h <= 0 || (w & 1) || (h & 1) || p_fps <= 0 || p_channels != 2) {
		return fail("Bad movie settings (even width and height, stereo audio).");
	}
	fps = p_fps;
	sample_rate = p_rate;
	channels = p_channels;
	audio.clear();
	audio_fed = 0;
	std::string err;
	CharString utf8 = path.utf8();
	if (!backend->begin(utf8.get_data(), w, h, fps, sample_rate, channels, bitrate, err)) {
		return fail(err);
	}
	return true;
}

bool KaToonTMedia::push_audio(const PackedByteArray &pcm16) {
	if (!backend) {
		error = "Not started.";
		return false;
	}
	audio = pcm16; // fed in step with the frames so the file interleaves
	return true;
}

bool KaToonTMedia::push_video_frame(const PackedByteArray &rgba, int64_t index) {
	if (!backend) {
		error = "Not started.";
		return false;
	}
	std::string err;
	// Audio up to and including this frame's end, so audio never lags video.
	int64_t upto = ((index + 1) * sample_rate) / fps;
	int64_t total = audio.size() / (2 * channels);
	if (upto > total) {
		upto = total;
	}
	if (upto > audio_fed) {
		size_t bytes = (size_t)(upto - audio_fed) * 2 * channels;
		if (!backend->add_audio(audio.ptr() + (size_t)audio_fed * 2 * channels, bytes, audio_fed, err)) {
			return fail(err);
		}
		audio_fed = upto;
	}
	if (!backend->add_frame(rgba.ptr(), index, err)) {
		return fail(err);
	}
	return true;
}

bool KaToonTMedia::finish() {
	if (!backend) {
		error = "Not started.";
		return false;
	}
	std::string err;
	int64_t total = audio.size() / (2 * channels);
	if (total > audio_fed) {
		size_t bytes = (size_t)(total - audio_fed) * 2 * channels;
		if (!backend->add_audio(audio.ptr() + (size_t)audio_fed * 2 * channels, bytes, audio_fed, err)) {
			return fail(err);
		}
		audio_fed = total;
	}
	bool ok = backend->finish(err);
	backend.reset();
	if (!ok) {
		error = String::utf8(err.c_str());
	}
	return ok;
}

void KaToonTMedia::cancel() {
	if (backend) {
		backend->cancel();
		backend.reset();
	}
}

bool KaToonTMedia::supported() {
#if defined(__ANDROID__) || defined(__APPLE__)
	return true;
#else
	return false;
#endif
}

} // namespace katoont
