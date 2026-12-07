"""The sharp aerial photo of 1 km tiles, for the street layer (street_ground reads it; never draped as it is).

    python3 tools/sites/aerial_hi.py <out dir> 508_6964 [509_6964 ...]

Queensland AerialOrtho image service (CC BY 4.0, credit in reference/photos/CREDITS.md), the service's newest
mosaic, MGA zone 56, 12.5 cm a pixel: <out dir>/<E>_<N>.jpg, 8000 x 8000, about 12 MB. Fetched in sixteen pieces
(the service caps one export) and joined. Tiles already there are skipped. Not for git: the project files hold
too little room for the whole city, so tiles go to the cloud disk (STREET_AERIAL=<out dir>) and are re-made
with this when a machine is new.
"""
import io
import os
import sys
import urllib.parse
import urllib.request

AERIAL = "https://spatial-img.information.qld.gov.au/arcgis/rest/services/TimeSeries/AerialOrtho_AllUsers/ImageServer"
PX, Q = 8000, 2000


def quarter(x0, y0, x1, y1):
    p = {"bbox": "%.2f,%.2f,%.2f,%.2f" % (x0, y0, x1, y1), "bboxSR": 28356, "imageSR": 28356, "size": "%d,%d" % (Q, Q),
         "format": "jpg", "compressionQuality": 90, "interpolation": "RSP_BilinearInterpolation", "f": "image"}
    req = urllib.request.Request(AERIAL + "/exportImage?" + urllib.parse.urlencode(p), headers={"User-Agent": "city-model-fetch"})
    for attempt in range(4):
        try:
            body = urllib.request.urlopen(req, timeout=600).read()
            if body[:1] != b"{":
                return body
            err = body[:200]
        except Exception as e:                              # noqa: BLE001 (a slow service: try again)
            err = e
    raise RuntimeError("export failed: %s" % (err,))


def tile(out, key):
    from PIL import Image
    dst = os.path.join(out, key + ".jpg")
    if os.path.exists(dst) and os.path.getsize(dst) > 1e6:
        return False
    e, n = (int(v) * 1000 for v in key.split("_"))
    im = Image.new("RGB", (PX, PX))
    k, m = PX // Q, 1000.0 * Q / PX
    for i in range(k):
        for j in range(k):
            part = Image.open(io.BytesIO(quarter(e + m * i, n + 1000 - m * (j + 1), e + m * (i + 1), n + 1000 - m * j)))
            im.paste(part.convert("RGB"), (Q * i, Q * j))
    os.makedirs(out, exist_ok=True)
    im.save(dst, quality=90)
    return True


if __name__ == "__main__":
    if len(sys.argv) < 3:
        print(__doc__)
    else:
        for k in sys.argv[2:]:
            print(k, "fetched" if tile(sys.argv[1], k) else "already there", flush=True)
