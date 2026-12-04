#!/bin/sh
# Zet de NSFW-classifier om naar Core ML (6 nov 2026, EigenBeeld.swift): Falconsai/nsfw_image_detection (ViT, Apache-2.0),
# vaste revisie, gewichten op 8 bit. Uitvoer: Modellen/NSFW.mlpackage (82 MB, niet in git), invoer "beeld" 224 × 224, uitvoer
# "kansen" [normal, nsfw]. Vergelijkt daarna met PyTorch. Nodig: python3 met torch, transformers, coremltools (venv hieronder).
set -e
cd "$(dirname "$0")"
rev=96cb0d0342c7afb80cab76ecc58b265fa44da256
venv="${NSFW_VENV:-$HOME/KAMELO/werkmappen/nsfw-venv}"
[ -x "$venv/bin/python" ] || { python3 -m venv "$venv"; "$venv/bin/pip" install -q torch transformers coremltools pillow safetensors; }
mkdir -p Modellen
"$venv/bin/python" -I - "$rev" Modellen/NSFW.mlpackage <<'PY'
import sys, torch, numpy as np, coremltools as ct, coremltools.optimize.coreml as cto
from transformers import ViTForImageClassification
from PIL import Image
rev, uit = sys.argv[1], sys.argv[2]
m = ViTForImageClassification.from_pretrained("Falconsai/nsfw_image_detection", revision=rev).eval()
assert m.config.id2label == {0: "normal", 1: "nsfw"}, m.config.id2label
class W(torch.nn.Module):
    def __init__(s, m): super().__init__(); s.m = m
    def forward(s, x): return torch.softmax(s.m(pixel_values=(x / 255.0 - 0.5) / 0.5).logits, dim=-1)
w = W(m).eval()
t = torch.jit.trace(w, torch.rand(1, 3, 224, 224) * 255)
ml = ct.convert(t, inputs=[ct.ImageType(name="beeld", shape=(1, 3, 224, 224), color_layout=ct.colorlayout.RGB)],
                outputs=[ct.TensorType(name="kansen")], minimum_deployment_target=ct.target.macOS15, compute_precision=ct.precision.FLOAT16)
ml = cto.linear_quantize_weights(ml, cto.OptimizationConfig(global_config=cto.OpLinearQuantizerConfig(mode="linear_symmetric")))
ml.short_description = "Falconsai/nsfw_image_detection (Apache-2.0), revisie " + rev + ". Uitvoer kansen: [normal, nsfw]."
ml.save(uit)
for i in range(3):
    x = torch.rand(1, 3, 224, 224) * 255
    a = w(x).detach().numpy()[0]
    b = ml.predict({"beeld": Image.fromarray(x[0].permute(1, 2, 0).numpy().astype(np.uint8))})["kansen"][0]
    assert abs(a[1] - b[1]) < 0.01, (a, b)
print("NSFW.mlpackage klaar en gelijk aan PyTorch")
PY
