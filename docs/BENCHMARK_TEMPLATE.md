# Matched free-roam benchmark template

Use this template only after runtime-integration gates R1–R3 have passed. A
public synthetic validation result is not a gameplay benchmark.

## Run identity

| Field | Baseline | Candidate |
| --- | --- | --- |
| Date and operator |  |  |
| Game and runtime revision |  |  |
| Native candidate revision |  |  |
| Hardware, macOS and power mode |  |  |
| Display mode, resolution, refresh rate and HDR |  |  |
| Graphics settings and upscaler configuration |  |  |
| Save file, location, time, weather and route |  |  |
| Warm-up duration and measured duration |  |  |
| Number of matched runs |  |  |

## Frame-time samples

Record frame times in milliseconds for each matched run. Keep raw captures
local when they contain game or account data; publish only authorized aggregate
values.

| Measure | Baseline | Candidate | Candidate − baseline |
| --- | ---: | ---: | ---: |
| Sample count |  |  |  |
| Mean |  |  |  |
| Median |  |  |  |
| 1% low |  |  |  |
| 0.1% low |  |  |  |
| P95 |  |  |  |
| P99 |  |  |  |
| Maximum |  |  |  |

## Resource and visual review

| Check | Baseline | Candidate | Evidence location |
| --- | --- | --- | --- |
| Peak memory pressure |  |  |  |
| Texture streaming backlog |  |  |  |
| Pipeline compilation backlog |  |  |  |
| GPU completion or fence failures |  |  |  |
| Visual differences, flicker or corruption |  |  |  |
| Fallback or original-dispatch activations |  |  |  |

## Interpretation

State whether the route, settings and sample counts were actually matched.
Report the distribution, not only an average FPS. Do not attribute a change to
native Metal work unless the baseline and candidate differ only by the reviewed
candidate revision and the candidate preserves visual output and synchronization
evidence.
