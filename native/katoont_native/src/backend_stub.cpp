// SPDX-License-Identifier: MIT
// Desktop and CI: no encoder. The GDScript side falls back to PngSequenceSink.
#if !defined(__ANDROID__) && !defined(__APPLE__)
#include "media_encoder.h"
#include "storage_singleton.h"

namespace katoont {
std::unique_ptr<Backend> make_backend() { return nullptr; }
bool platform_exclude_from_backup(const char *) { return false; }
bool platform_is_excluded_from_backup(const char *) { return false; }
} // namespace katoont
#endif
