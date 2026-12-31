"""Downloads models from Poly Haven (CC0) and checks every file against the hash the site gives.

python3 -I fetch_polyhaven.py <folder> <1k|2k|4k> <model> [<model> ...]

It uses the site's public API, which asks every program to say its name: AGENT, below.
"""

import concurrent.futures
import hashlib
import json
import os
import sys
import urllib.request

API, FILES = "https://api.polyhaven.com/", "https://dl.polyhaven.org/"
AGENT = "godot-vegetation/1.0 (downloads CC0 models for a game)"


def get(url):
    if not url.startswith((API, FILES)):
        raise ValueError(f"not Poly Haven: {url}")
    request = urllib.request.Request(url, headers={"User-Agent": AGENT})
    return urllib.request.urlopen(request, timeout=120).read()


def is_there(path, info):
    if not os.path.exists(path):
        return False
    with open(path, "rb") as file:
        return hashlib.md5(file.read()).hexdigest() == info["md5"]


def fetch_file(folder, name, info):
    """Writes one file of a model, unless it is there already. Returns its size."""
    path = os.path.realpath(os.path.join(folder, name))
    if not path.startswith(os.path.realpath(folder) + os.sep):
        raise ValueError(f"a file out of its folder: {name}")
    if not is_there(path, info):
        data = get(info["url"])
        if hashlib.md5(data).hexdigest() != info["md5"]:
            raise ValueError(f"wrong hash: {name}")
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "wb") as file:
            file.write(data)
    return info["size"]


def fetch_model(folder, size, model):
    main_file = json.loads(get(f"{API}files/{model}"))["gltf"][size]["gltf"]
    files = {os.path.basename(main_file["url"]): main_file, **main_file.get("include", {})}
    with concurrent.futures.ThreadPoolExecutor(6) as pool:
        sizes = pool.map(lambda each: fetch_file(os.path.join(folder, model), *each), files.items())
        print(model, len(files), "files", f"{sum(sizes) / 1e6:.0f} MB", flush=True)


if __name__ == "__main__":
    if len(sys.argv) < 4:
        sys.exit(__doc__)
    for model in sys.argv[3:]:
        fetch_model(sys.argv[1], sys.argv[2], model)
