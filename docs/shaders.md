# Write GPU shaders in moi

The host compiles a typed subset of moi to native GPU programs. A canvas image effect needs only the SDK. Select `"renderer": "gpu"` in `moi.json`, place a PNG at `assets/tiles.png` and copy [ripple.moi](../examples/shaders/ripple.moi) into `shaders/`.

```scheme
(defshader ripple :fragment [source uv color]
  (uniforms {.time float .strength float .frequency float})
  (let* [wave (sin (+ (* uv.y frequency) time))
         offset (* wave strength)
         position (+ uv (vec2 offset 0.0))]
    (* color (sample source position))))
```

In a draw callback with `moi/canvas` imported, pass a destination rectangle and time in seconds. Supply all four numbers, padding unused slots with zero.

```scheme
(canvas/shader-image "tiles.png" box "ripple" (list seconds 0.012 24.0 0.0))
```

The program receives one texture, normalized coordinates and an RGBA tint. Return a `vec4`. Multiplying by the tint preserves opacity. A fourth parameter in the argument list can receive the entire uniform `vec4` instead of naming fields. For [grayscale.moi](../examples/shaders/grayscale.moi), use `"grayscale"` and `'(0.8 0 0 0)` for 80% desaturation. The return value is `'gpu` on success or `'fallback` when the original image was drawn. No CPU emulation occurs.

## Check and build

Run `moi check .` for source diagnostics without a GPU. The filename stem and shader name must match. Start the name with a letter and use ASCII letters, digits, hyphens or underscores. Keep [handwritten variants](canvas.md#project-shaders) under different names. A release build compiles only the target variants and ships bytecode. Windows needs DXC and glslc, Linux and Android use glslc, and macOS uses the Xcode Metal tools. Cache keys include generated code, stage, compiler and flags.

## Expressions

- Use finite float literals, booleans, `vec2`, `vec3` or `vec4`. A vector constructor takes one repeated scalar or its exact component count. Swizzles use either `xyzw` or `rgba` per suffix. For example, `pixel.bgra` swaps red and blue.
- Use `let` for independent bindings and `let*` for sequential bindings. A `defn` helper has a single expression and receives its inputs explicitly. The compiler specializes it at each call.
- Combine floats and vectors with `+`, `-`, `*`, `/`, `min`, `max`, `mod`, `pow`, `clamp`, `step`, `smoothstep` and `mix`. Scalars broadcast to the vector width. Unary functions include `abs floor ceil fract sqrt sin cos tan asin acos exp exp2 log log2 sign saturate`. Vector operations include `length normalize dot distance cross reflect`. Angles use radians.
- Compare floats with `= < <= > >=`. Combine booleans with `and or not`. Select equal types with `if` or `(cond (when test => a) (else => b))`. The GPU can evaluate both alternatives. Avoid undefined arithmetic even in an unselected arm.
- Shader files contain data read by the host. There is no application import, arbitrary Scheme evaluation, recursion or allocation on the GPU. Limits are 65,536 characters per file, 4,096 visited expressions per stage and 96 levels of expression nesting.

## Graphics pipelines

Put both stages in one lowercase file, for example [shaders/pipelines/sprite.moi](../examples/shaders/pipelines/sprite.moi). Copy [colors.moi](../examples/shaders/lib/colors.moi) to `shaders/lib/` too. A generated program can coexist with [handwritten pipelines](canvas.md#pipeline-shaders-for-packages) with different names. The build produces a single `shaders/pipelines.json`. Use `moi-gpu` on desktop to draw a mesh.

```scheme
(use colors)

(defshader sprite :vertex
  (inputs {.position vec2 .texcoord vec2 .color vec4})
  (uniforms {.projection mat4 .gain vec4})
  (vertex (* projection (vec4 position 0 1))
    {.uv texcoord .ink (tint color gain)}))

(defshader sprite :fragment
  (inputs {.uv vec2 .ink vec4})
  (textures [atlas])
  (tint (sample atlas uv) ink))
```

Vertex inputs follow the application's `gpu/layout` attribute order. This example uses a 32-byte stride with two float2 attributes and one float4 at offsets 0, 8 and 16. The first `vertex` argument is the clip-space position. Up to 16 interpolated float or vector fields must match the fragment inputs by name, type and order. The fragment returns RGBA. A stage can bind up to eight sampled textures, starting at slot zero.

Each stage's uniform block uses slot zero. Each field starts a new 16-byte slot. Pack a `mat4` as four consecutive vec4 **columns**. The example uses 80 bytes, with `gain` at byte 64. Use `(* matrix vector)`, `(* left-matrix right-matrix)`, `(transpose matrix)` and `(mat4 column0 column1 column2 column3)`. The manifest records field slots, types and total bytes. Always upload the full declared block. Unused resource bindings may be removed by native compilers and fail SPIR-V validation.

## Specialization and live edits

Use `(use colors)` to load a file of helpers, constants and macros from the project's `shaders/lib/`. Up to 16 distinct libraries can be loaded. Imports are one level deep. Pass values explicitly to helpers. Each `defmacro` argument is compiled in its caller's scope at each use, so use a local binding to share expensive results. Only the chosen arm of `static-if` is compiled. Its condition must be a boolean literal or a boolean constant.

```scheme
(defconst perceptual #t)
(defmacro weights [weighted?]
  (static-if weighted? (vec3 0.2126 0.7152 0.0722) (vec3 (/ 1 3))))
```

See [Grayscale](../examples/shaders/grayscale.moi) for the call. Run `moi check . --show-shaders` to print generated sources. The compiler emits HLSL for Direct3D and for pipeline SPIR-V, GLSL for canvas SPIR-V and Metal for macOS. Target builds ship bytecode and binding metadata only.

In `moi dev`, saving a shader rebuilds changed variants in a separate directory. A failed compilation keeps the previous generation active. A successful edit refreshes the primary canvas while retaining the current model. A rejected replacement for an active canvas program leaves the previous programs intact. A shader-only edit does not rerun startup. Explicit package pipelines and kernels are owned by the app. Recreate those handles to load the new bytecode. Run `moi restart` if they are created at startup.

## Compute

Copy [scale.moi](../examples/shaders/pipelines/scale.moi) into `shaders/pipelines/`. A compute file contains one compute stage. A compute kernel reads a packed vec4 storage buffer and writes one vec4 at each active output index. The zero-based index is a float, exact over the supported buffer size.

```scheme
(defshader scale :compute [index value]
  (workgroup 64)
  (uniforms {.gain float})
  (+ (* value gain) (vec4 index)))
```

From moi 2.25, `(input-count)` gives the valid source length, `(input-at i)` reads any source record, and `(lane-index)` and `(group-index)` give the zero-based local and group numbers. Indices must be floats. A nonnegative in-range index truncates toward zero. Out-of-range reads return zero.

[Counts](../examples/shaders/pipelines/counts.moi) reverses the input’s first channel and reports each group’s active size and highest lane. Try 65 records to exercise a partially filled group.

```scheme
(defshader counts :compute [index value]
  (workgroup 64)
  (shared 2)
  (phases
    (atomic-add! 0 1)
    (atomic-max! 1 (lane-index))
    (barrier)
    (let [other (input-at (- (input-count) 1 index))]
      (vec4 (shared-ref 0) (shared-ref 1) (group-index) other.x))))
```

`shared` reserves 1–4096 zeroed unsigned 32-bit counters per group. Inside `phases`, apply atomic adds or maxima at an index. Invalid indices have no effect. Values truncate after clamping to 0–16,777,215. Addition wraps at 32 bits and results convert to float, so keep integer totals below 2²⁴ for exact results. Avoid combining different operations on one counter without an intervening barrier. `(shared-ref i)` reads a counter in the final expression. Separate updates and the result with `(barrier)`. Only top-level phase operations can synchronize. Inactive lanes reach all barriers without updating counters or writing output. Groups cannot synchronize with each other.

With moi-gpu 0.4.0, allocate two `:storage` buffers, upload once, and use `gpu/dispatch-into!` to chain passes. A smaller destination limits the output count while `input-at` can still read the entire source. Start an asynchronous `gpu/download!` only for the final buffer. Keep independent CPU fallback logic when GPU work can miss a simulation deadline.

Use 1–128 invocations per group. The compiler guards the tail of a partial group. SDL binds read-only storage at slot zero, writable storage at slot zero in its separate namespace, the record count in uniform buffer zero and optional parameters in buffer one. In `moi-gpu` 0.3.0 on desktop, submit packed records with `gpu/dispatch!`, poll `gpu/read-result!` on later frames and release each job, even on cancellation. The limit is 65,535 groups and 64 MiB per buffer. Recreate resources after a renderer reset. Without an SDL GPU device, select an application fallback. Canvas effects do not require this package.
