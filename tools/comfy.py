"""Small client for the local ComfyUI (shared with ZombieGame: F:\\ZombieGame\\tools\\ComfyUI_windows_portable).

Start ComfyUI first with start-comfyui.cmd. Same workflows as ZombieGame's make-sprite.ps1 / h3.ps1:
  * animagine(): Animagine XL 4.0 + PixelArtRedmond LoRA (fast text-to-image, ~10 s)
  * h3():        MiniMax H3 Image edit (keeps a reference picture's look; used for animation poses)
"""
import json
import time
import urllib.parse
import urllib.request
from pathlib import Path

API = "http://127.0.0.1:8188"
COMFY = Path(r"F:\ZombieGame\tools\ComfyUI_windows_portable")
INPUT = COMFY / "ComfyUI" / "input"


def _post(wf):
    body = json.dumps({"prompt": wf}).encode("utf-8")
    req = urllib.request.Request(API + "/prompt", data=body, headers={"Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req) as r:
            return json.load(r)["prompt_id"]
    except urllib.error.HTTPError as e:
        raise RuntimeError("ComfyUI rejected the job: " + e.read().decode("utf-8", "replace")[:800])


def _wait(pid, out_file, node="9", timeout=1800):
    t0 = time.time()
    while time.time() - t0 < timeout:
        time.sleep(1.0)
        with urllib.request.urlopen(f"{API}/history/{pid}") as r:
            entry = json.load(r).get(pid)
        if not entry:
            continue
        if entry.get("status", {}).get("status_str") == "error":
            raise RuntimeError("ComfyUI failed on this job - see its console.")
        if entry.get("outputs"):
            img = entry["outputs"][node]["images"][0]
            q = urllib.parse.urlencode({"filename": img["filename"], "subfolder": img["subfolder"], "type": "output"})
            Path(out_file).parent.mkdir(parents=True, exist_ok=True)
            with urllib.request.urlopen(f"{API}/view?{q}") as r, open(out_file, "wb") as f:
                f.write(r.read())
            return time.time() - t0
    raise RuntimeError("Timed out waiting for ComfyUI.")


def animagine(prompt, negative, out_file, width=1024, height=1024, seed=1, steps=28, cfg=5.0,
              lora_strength=0.35, prefix="critterclash"):
    wf = {
        "4": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": "animagine-xl-4.0-opt.safetensors"}},
        "10": {"class_type": "LoraLoader", "inputs": {"model": ["4", 0], "clip": ["4", 1], "lora_name": "PixelArtRedmond-Lite64.safetensors",
                                                     "strength_model": lora_strength, "strength_clip": lora_strength}},
        "5": {"class_type": "EmptyLatentImage", "inputs": {"width": width, "height": height, "batch_size": 1}},
        "6": {"class_type": "CLIPTextEncode", "inputs": {"text": prompt, "clip": ["10", 1]}},
        "7": {"class_type": "CLIPTextEncode", "inputs": {"text": negative, "clip": ["10", 1]}},
        "3": {"class_type": "KSampler", "inputs": {"seed": seed, "steps": steps, "cfg": cfg, "sampler_name": "euler_ancestral",
                                                  "scheduler": "normal", "denoise": 1, "model": ["10", 0], "positive": ["6", 0],
                                                  "negative": ["7", 0], "latent_image": ["5", 0]}},
        "8": {"class_type": "VAEDecode", "inputs": {"samples": ["3", 0], "vae": ["4", 2]}},
        "9": {"class_type": "SaveImage", "inputs": {"filename_prefix": prefix, "images": ["8", 0]}},
    }
    return _wait(_post(wf), out_file)


def h3(prompt, images, out_file, width=1024, height=1024, seed=1234, prefix="critterclash_h3"):
    """images: file names inside ComfyUI\\input -> <Picture 1>, <Picture 2> ... in the prompt."""
    cond = {"clip": ["2", 0], "vae": ["3", 0], "prompt": prompt, "width": width, "height": height}
    wf = {
        "1": {"class_type": "UNETLoader", "inputs": {"unet_name": "minimax_h3_image_pruned_w4a8.safetensors", "weight_dtype": "default"}},
        "2": {"class_type": "CLIPLoader", "inputs": {"clip_name": "qwen3vl_32b_minimax_h3_nvfp4_awq.safetensors", "type": "minimax"}},
        "3": {"class_type": "VAELoader", "inputs": {"vae_name": "minimax_h3_image_vae_fp16.safetensors"}},
    }
    for i, name in enumerate(images):
        wf[f"img{i + 1}"] = {"class_type": "LoadImage", "inputs": {"image": name}}
        cond[f"images.image_{i + 1}"] = [f"img{i + 1}", 0]
    wf["5"] = {"class_type": "MiniMaxH3ImageConditioning", "inputs": cond}
    wf["6"] = {"class_type": "ConditioningZeroOut", "inputs": {"conditioning": ["5", 0]}}
    wf["7"] = {"class_type": "KSampler", "inputs": {"model": ["1", 0], "positive": ["5", 0], "negative": ["6", 0], "latent_image": ["5", 1],
                                                   "seed": seed, "steps": 6, "cfg": 1, "sampler_name": "euler", "scheduler": "simple", "denoise": 1}}
    wf["8"] = {"class_type": "VAEDecode", "inputs": {"samples": ["7", 0], "vae": ["3", 0]}}
    wf["9"] = {"class_type": "SaveImage", "inputs": {"filename_prefix": prefix, "images": ["8", 0]}}
    return _wait(_post(wf), out_file)


def reference(sprite_png, name, width=1024, height=1024):
    """Copy a pixel sprite onto a flat grey canvas in ComfyUI\\input (nearest-neighbour upscale).
    Returns (file name, scale factor) - frames are pixelized back down by the same factor."""
    from PIL import Image
    s = Image.open(sprite_png).convert("RGBA")
    k = max(1, int(min(height * 0.7 / s.height, width * 0.7 / s.width)))
    s = s.resize((s.width * k, s.height * k), Image.NEAREST)
    c = Image.new("RGBA", (width, height), (200, 200, 200, 255))
    c.alpha_composite(s, ((width - s.width) // 2, (height - s.height) // 2 + height // 20))
    c.convert("RGB").save(INPUT / name)
    return name, k


def locked_pose(prompt, negative, look_img, pose_img, out_file, width=768, height=768, seed=1, steps=28, cfg=5.0,
                look_weight=0.8, pose_strength=0.75, lora_strength=0.35, prefix="critterclash_locked"):
    """Redraw a pose frame so it matches the base sprite (2026-12-12 test).
    look_img: the base sprite (ComfyUI\\input name) -> IP-Adapter Plus SDXL keeps its colours, markings and face.
    pose_img: a frame with the wanted pose (e.g. an H3 frame) -> its edges (Canny) drive ControlNet Union SDXL.
    Needs custom_nodes/ComfyUI_IPAdapter_plus, models/ipadapter/ip-adapter-plus_sdxl_vit-h.safetensors,
    models/clip_vision/CLIP-ViT-H-14-laion2B-s32B-b79K.safetensors, models/controlnet/xinsir-union-sdxl-promax.safetensors."""
    wf = {
        "4": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": "animagine-xl-4.0-opt.safetensors"}},
        "10": {"class_type": "LoraLoader", "inputs": {"model": ["4", 0], "clip": ["4", 1], "lora_name": "PixelArtRedmond-Lite64.safetensors",
                                                     "strength_model": lora_strength, "strength_clip": lora_strength}},
        "20": {"class_type": "IPAdapterModelLoader", "inputs": {"ipadapter_file": "ip-adapter-plus_sdxl_vit-h.safetensors"}},
        "21": {"class_type": "CLIPVisionLoader", "inputs": {"clip_name": "CLIP-ViT-H-14-laion2B-s32B-b79K.safetensors"}},
        "22": {"class_type": "LoadImage", "inputs": {"image": look_img}},
        "23": {"class_type": "IPAdapterAdvanced", "inputs": {"model": ["10", 0], "ipadapter": ["20", 0], "image": ["22", 0], "clip_vision": ["21", 0],
                                                            "weight": look_weight, "weight_type": "linear", "combine_embeds": "concat",
                                                            "start_at": 0.0, "end_at": 1.0, "embeds_scaling": "V only"}},
        "30": {"class_type": "ControlNetLoader", "inputs": {"control_net_name": "xinsir-union-sdxl-promax.safetensors"}},
        "31": {"class_type": "SetUnionControlNetType", "inputs": {"control_net": ["30", 0], "type": "canny/lineart/anime_lineart/mlsd"}},
        "32": {"class_type": "LoadImage", "inputs": {"image": pose_img}},
        "33": {"class_type": "Canny", "inputs": {"image": ["32", 0], "low_threshold": 0.3, "high_threshold": 0.7}},
        "6": {"class_type": "CLIPTextEncode", "inputs": {"text": prompt, "clip": ["10", 1]}},
        "7": {"class_type": "CLIPTextEncode", "inputs": {"text": negative, "clip": ["10", 1]}},
        "34": {"class_type": "ControlNetApplyAdvanced", "inputs": {"positive": ["6", 0], "negative": ["7", 0], "control_net": ["31", 0],
                                                                  "image": ["33", 0], "strength": pose_strength, "start_percent": 0.0,
                                                                  "end_percent": 0.8, "vae": ["4", 2]}},
        "5": {"class_type": "EmptyLatentImage", "inputs": {"width": width, "height": height, "batch_size": 1}},
        "3": {"class_type": "KSampler", "inputs": {"seed": seed, "steps": steps, "cfg": cfg, "sampler_name": "euler_ancestral",
                                                  "scheduler": "normal", "denoise": 1, "model": ["23", 0], "positive": ["34", 0],
                                                  "negative": ["34", 1], "latent_image": ["5", 0]}},
        "8": {"class_type": "VAEDecode", "inputs": {"samples": ["3", 0], "vae": ["4", 2]}},
        "9": {"class_type": "SaveImage", "inputs": {"filename_prefix": prefix, "images": ["8", 0]}},
    }
    return _wait(_post(wf), out_file)
