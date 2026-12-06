extends RefCounted
class_name Overpour
## Overpour's quality cost (John, 6 Dec 2026: overpour gets a quality cost, to give the
## pour some stakes. It replaces his 2 Dec "no direct quality penalty" ruling).
##
## Before this the engineer quietly took up to 25% off for concrete used past 1.4x the
## slab, 6% for each 0.1x, and nobody was told. Now it's deliberate and said up front:
##   - every crew gets ALLOW x the slab free (spill over the forms, the screed's roll, the
##     washout; the bots' line hand runs about 1.3x to 1.5x),
##   - past that, WASTE_K % off the quality for each 0.1x more, at most WASTE_MAX,
##   - the toolbox talk says so on the first two floors, and the slab report names it with
##     how to avoid it.
## A quality cost only, never pay (PAY RULE: shovelling the extra still pays only where
## it fills a low spot, shovel_crew.gd).
## (Tried 6 Dec and left out: a second cost for the slab left high. At grading the bots
## leave a third of the slab over level, so it hit every crew the same and said nothing.)

const ALLOW := 1.3
const WASTE_K := 4.0
const WASTE_MAX := 15.0

## [[label, quality points off]] for the engineer's report.
static func rows(pour) -> Array:
	var ratio: float = pour.poured / maxf(0.001, pour.needed())
	return [["Overpoured: %.2fx the slab (%.1fx allowed)" % [ratio, ALLOW], minf(WASTE_MAX, maxf(0.0, ratio - ALLOW) * WASTE_K * 10.0)]]
