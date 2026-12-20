#!/usr/bin/env python3
"""Export the MobileNetV3-Small key embedding model for Key Library.

The app expects a float32 TFLite model with:
  input:  float32 [1, 224, 224, 3], raw RGB values in the range 0-255
  output: float32 [1, 576]

Install the export dependencies (TensorFlow 2.22.0 / Keras 3.16.0 were used
for the bundled model):
  uv pip install tensorflow-cpu==2.22.0 keras==3.16.0

The ImageNet weights are downloaded by Keras on the first run.

Example:
  python export_key_embedding.py \
      --weights mobilenet_v3_small --input-range 0-255 \
      --output assets/models/key_embedding_v1.tflite \
      --manifest assets/models/key_embedding_v1.json
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import sys
import warnings
from pathlib import Path

os.environ.setdefault("TF_CPP_MIN_LOG_LEVEL", "3")

import numpy as np
import tensorflow as tf
import keras


INPUT_SHAPE = (224, 224, 3)
EMBEDDING_DIMENSIONS = 576


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--weights",
        default="mobilenet_v3_small",
        choices=("mobilenet_v3_small",),
        help="Backbone to export (only MobileNetV3-Small is supported).",
    )
    parser.add_argument(
        "--input-range",
        default="0-255",
        choices=("0-255",),
        help="Raw input value range expected by the exported model.",
    )
    parser.add_argument(
        "--output",
        default="assets/models/key_embedding_v1.tflite",
        help="Destination path for the generated TFLite flatbuffer.",
    )
    parser.add_argument(
        "--manifest",
        default=None,
        help="Optional model manifest JSON to update with the new checksum.",
    )
    parser.add_argument(
        "--export-command",
        default=None,
        help="Command text to store in the manifest. Defaults to the current invocation.",
    )
    return parser.parse_args()


def build_model() -> keras.Model:
    model = keras.applications.MobileNetV3Small(
        weights="imagenet",
        include_top=False,
        pooling="avg",
        input_shape=INPUT_SHAPE,
        include_preprocessing=True,
    )
    return model


def convert_model(model: keras.Model) -> bytes:
    @tf.function(
        input_signature=[
            tf.TensorSpec(shape=(1, *INPUT_SHAPE), dtype=tf.float32, name="image")
        ]
    )
    def serve(image: tf.Tensor) -> dict[str, tf.Tensor]:
        return {"embedding": model(image, training=False)}

    concrete = serve.get_concrete_function()
    converter = tf.lite.TFLiteConverter.from_concrete_functions([concrete], serve)
    converter.optimizations = []
    converter.target_spec.supported_ops = [tf.lite.OpsSet.TFLITE_BUILTINS]
    return bytes(converter.convert())


def verify_model(model: keras.Model, tflite_model: bytes) -> None:
    if len(tflite_model) < 16 or tflite_model[4:8] != b"TFL3":
        raise RuntimeError("Converted output is not a TFLite flatbuffer.")

    interpreter = tf.lite.Interpreter(model_content=tflite_model)
    interpreter.allocate_tensors()
    inputs = interpreter.get_input_details()
    outputs = interpreter.get_output_details()

    if len(inputs) != 1 or len(outputs) != 1:
        raise RuntimeError(
            f"Expected one input and one output, got {len(inputs)} and {len(outputs)}."
        )

    input_detail = inputs[0]
    output_detail = outputs[0]
    if tuple(input_detail["shape"]) != (1, *INPUT_SHAPE):
        raise RuntimeError(
            f"Unexpected input shape {tuple(input_detail['shape'])}; "
            f"expected {(1, *INPUT_SHAPE)}."
        )
    if input_detail["dtype"] != np.float32:
        raise RuntimeError(f"Unexpected input dtype {input_detail['dtype']}.")
    if tuple(output_detail["shape"]) != (1, EMBEDDING_DIMENSIONS):
        raise RuntimeError(
            f"Unexpected output shape {tuple(output_detail['shape'])}; "
            f"expected {(1, EMBEDDING_DIMENSIONS)}."
        )
    if output_detail["dtype"] != np.float32:
        raise RuntimeError(f"Unexpected output dtype {output_detail['dtype']}.")

    rng = np.random.default_rng(7)
    sample = rng.integers(0, 256, size=(1, *INPUT_SHAPE), dtype=np.uint8).astype(
        np.float32
    )
    interpreter.set_tensor(input_detail["index"], sample)
    interpreter.invoke()
    tflite_output = interpreter.get_tensor(output_detail["index"])
    keras_output = model(sample, training=False).numpy()

    if not np.isfinite(tflite_output).all():
        raise RuntimeError("TFLite model produced non-finite values.")
    if float(np.linalg.norm(tflite_output)) < 1e-6:
        raise RuntimeError("TFLite model produced a degenerate embedding.")
    max_diff = float(np.max(np.abs(tflite_output - keras_output)))
    if max_diff > 1e-3:
        raise RuntimeError(
            f"TFLite output differs from the Keras model (max diff {max_diff})."
        )

    print(
        "Verified TFLite model: "
        f"input {tuple(input_detail['shape'])} {input_detail['dtype']}, "
        f"output {tuple(output_detail['shape'])} {output_detail['dtype']}, "
        f"max diff vs Keras {max_diff:.2e}"
    )


def update_manifest(
    manifest_path: Path,
    sha256_hex: str,
    export_command: str,
) -> None:
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    tensorflow_version = tf.__version__
    keras_version = keras.__version__
    manifest["status"] = "exported"
    manifest["weights"] = (
        "MobileNetV3-Small (ImageNet-1k), classifier head removed, "
        "global average pooling retained"
    )
    manifest["provenance"] = (
        "MobileNetV3-Small weights='imagenet' from Keras Applications "
        f"{keras_version}, exported with TensorFlow {tensorflow_version} as "
        "float32 without quantization. Inputs are raw RGB 0-255; preprocessing "
        "rescaling is included in the model."
    )
    manifest["exportCommand"] = export_command
    manifest["assetSha256"] = sha256_hex
    manifest_path.write_text(
        json.dumps(manifest, indent=2, ensure_ascii=True) + "\n",
        encoding="utf-8",
    )
    print(f"Updated manifest {manifest_path}")


def main() -> int:
    args = parse_args()
    warnings.filterwarnings("ignore", category=UserWarning)

    output_path = Path(args.output)
    output_path.parent.mkdir(parents=True, exist_ok=True)

    print(f"Building {args.weights} with ImageNet weights...")
    model = build_model()

    print("Converting to float32 TFLite...")
    tflite_model = convert_model(model)
    verify_model(model, tflite_model)

    temp_path = output_path.with_suffix(output_path.suffix + ".tmp")
    temp_path.write_bytes(tflite_model)
    temp_path.replace(output_path)

    sha256_hex = hashlib.sha256(tflite_model).hexdigest()
    print(f"Wrote {output_path} ({len(tflite_model)} bytes)")
    print(f"SHA-256: {sha256_hex}")

    if args.manifest:
        export_command = args.export_command or " ".join(
            ["python", Path(sys.argv[0]).name, *sys.argv[1:]]
        )
        update_manifest(Path(args.manifest), sha256_hex, export_command)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
