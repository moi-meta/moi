;; Native stage interfaces. HLSL serves DXC and glslc. Metal uses explicit attributes.
(define (group-barrier hlsl?)
  (if hlsl? "GroupMemoryBarrierWithGroupSync()" "threadgroup_barrier(mem_flags::mem_threadgroup)"))
(define (stage-header program out hlsl? type-name)
  (define stage (shader-stage program))
  (define v? (eq? stage ':vertex))
  (define compute? (eq? stage ':compute))
  (define shared (shader-shared program))
  (define textures (iota (length (shader-textures program))))
  (define space (if v? 0 2))
  (define n (shader-slots program))
  (define inputs (shader-inputs program))
  (define outputs (shader-outputs program))
  (define (line fmt . args) (apply fprintf out fmt args) (newline out))
  (define (attribute t i attr?)
    (line "    ~a a~a ~a;" (type-name t) i
          (cond [hlsl? (format ": TEXCOORD~a" i)]
                [attr? (format "[[attribute(~a)]]" i)]
                [else (format "[[user(locn~a)]]" i)])))
  (unless hlsl? (line "#include <metal_stdlib>\nusing namespace metal;"))
  (when (pair? inputs)
    (line "struct Input {")
    ;; DXIL matches the signature registers as well as the semantic names.
    ;; Reserve position before the interpolated TEXCOORDs in both stages.
    (when (and hlsl? (not v?)) (line "    float4 pos : SV_Position;"))
    (for-each (lambda (item i) (attribute (cadr item) i v?)) inputs (iota (length inputs)))
    (line "};"))
  (when v?
    (line "struct Output {\n    float4 pos ~a;" (if hlsl? ": SV_Position" "[[position]]"))
    (for-each (lambda (p i) (attribute (operand-type (cdr p)) i #f)) outputs (iota (length outputs)))
    (line "};"))
  (cond
    [compute?
     (if hlsl?
         (begin
           ;; SDL's D3D12 views are raw buffers. Address the four lanes in bytes.
           (line "ByteAddressBuffer dataIn : register(t0, space0);")
           (line "RWByteAddressBuffer dataOut : register(u0, space1);")
           (line "cbuffer Dispatch : register(b0, space2) { uint4 limits; };")
           (when (> n 0) (line "cbuffer Params : register(b1, space2) { float4 params[~a]; };" n))
           (when shared (line "groupshared uint scratch[~a];" shared))
           (line "[numthreads(~a,1,1)]\nvoid main(uint3 gid : SV_DispatchThreadID) {\n    uint idx = gid.x;" (shader-group program)))
         (let ([i (if (zero? n) 1 2)])
           (line "kernel void main0(uint idx [[thread_position_in_grid]], constant uint4 &limits [[buffer(0)]],")
           (when (> n 0) (line "    constant float4 *params [[buffer(1)]],"))
           (line "    device const float4 *dataIn [[buffer(~a)]], device float4 *dataOut [[buffer(~a)]]) {" i (+ 1 i))))
     ;; Legacy dispatches leave y at zero. Resident jobs may map a prefix
     ;; while retaining random access to every uploaded source record.
     (line "    uint inputCount = max(limits.x, limits.y);")
     (if shared
         (begin
           (unless hlsl? (line "    threadgroup atomic_uint scratch[~a];" shared))
           (line "    for (uint j = idx % ~au; j < ~au; j += ~au) {" (shader-group program) shared (shader-group program))
           (line "        ~a;" (if hlsl? "scratch[j] = 0u" "atomic_store_explicit(&scratch[j], 0u, memory_order_relaxed)"))
           (line "    }")
           (line "    ~a;" (group-barrier hlsl?))
           (line "    float4 recordValue = float4(0.0, 0.0, 0.0, 0.0);")
           (line "    if (idx < limits.x) recordValue = ~a;" (if hlsl? "asfloat(dataIn.Load4(idx * 16))" "dataIn[idx]")))
         (begin
           (line "    if (idx >= limits.x) return;")
           (line "    float4 recordValue = ~a;" (if hlsl? "asfloat(dataIn.Load4(idx * 16))" "dataIn[idx]"))))]
    [hlsl?
     (when (> n 0)
       (line "cbuffer Params : register(b0, space~a) { float4 params[~a]; };" (+ 1 space) n))
     (for-each (lambda (i)
       (line "Texture2D image~a : register(t~a, space~a);" i i space)
       (line "SamplerState sampling~a : register(s~a, space~a);" i i space)) textures)
     (line "~a main(~a)~a {" (if v? "Output" "float4") (if (pair? inputs) "Input inputData" "")
           (if v? "" " : SV_Target"))]
    [else
     (let ([args (append (if (pair? inputs) '("Input inputData [[stage_in]]") '())
                         (if (zero? n) '() '("constant float4 *params [[buffer(0)]]"))
                         (map (lambda (i)
                                (format "texture2d<float> image~a [[texture(~a)]], sampler sampling~a [[sampler(~a)]]" i i i i))
                              textures))])
       (fprintf out "~a main0(" (if v? "vertex Output" "fragment float4"))
       (unless (null? args)
         (display (car args) out)
         (for-each (lambda (s) (fprintf out ", ~a" s)) (cdr args)))
       (line ") {"))]))
