class_name FrameStats
extends RefCounted
## Frame-time statistics for the performance gate (G07, KAT-003 V1.0 s10).
## Targets (proposed): p95 frame interval <= 16.7 ms on the capable tier and
## <= 33.3 ms on the supported lower tier. Pure functions, unit tested.

const JANK_FACTOR := 2.0  ## a frame longer than 2x the median counts as jank


## Percentile (0..100) by nearest rank over unsorted samples. 0.0 when empty.
static func percentile(samples: PackedFloat64Array, pct: float) -> float:
	if samples.is_empty():
		return 0.0
	var sorted := samples.duplicate()
	sorted.sort()
	var rank := int(ceil(clampf(pct, 0.0, 100.0) / 100.0 * sorted.size()))
	return sorted[maxi(rank - 1, 0)]


static func summarise(frame_ms: PackedFloat64Array) -> Dictionary:
	var median := percentile(frame_ms, 50.0)
	var jank := 0
	for v in frame_ms:
		if v > median * JANK_FACTOR:
			jank += 1
	return {
		"frames": frame_ms.size(),
		"median_ms": snappedf(median, 0.01),
		"p95_ms": snappedf(percentile(frame_ms, 95.0), 0.01),
		"p99_ms": snappedf(percentile(frame_ms, 99.0), 0.01),
		"jank_frames": jank,
	}


## "capable" must hold p95 <= 16.7 ms, "lower" <= 33.3 ms.
static func meets_target(summary: Dictionary, tier: String) -> bool:
	var limit := 16.7 if tier == "capable" else 33.3
	return int(summary.get("frames", 0)) > 0 and float(summary["p95_ms"]) <= limit
