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
