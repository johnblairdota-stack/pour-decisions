One file per area of hand-noted street blocks (spire.json, riverlight.json, tannery.json, bowen.json), same keys as
../street_frontage.json. tools/city/frontage_spec.py joins them, so parallel threads never edit the same file.
