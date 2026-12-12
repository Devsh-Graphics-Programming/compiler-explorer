// ============================================================================
// Tutorial: How to Create Nabla HLSL Concepts
// Compiler Explorer: https://godbolt.devsh.eu  |  Compiler: NSC  |  Flags: -T cs_6_6
// ============================================================================

#include <nbl/builtin/hlsl/concepts.hlsl>
#include <nbl/builtin/hlsl/concepts/core.hlsl>
#include <nbl/builtin/hlsl/concepts/vector.hlsl>

namespace my_concepts
{

// ============================================================================
// EXAMPLE 1: Boolean & Composed Concepts (`NBL_BOOL_CONCEPT`)
//
// Use `NBL_BOOL_CONCEPT` whenever your concept is a boolean expression built
// from type traits or existing concepts. Supports default template parameters.
// ============================================================================
template<typename T>
NBL_BOOL_CONCEPT ArithmeticScalar =
    nbl::hlsl::concepts::FloatingPointScalar<T> || nbl::hlsl::concepts::IntegralScalar<T>;

template<typename T, typename U = T>
NBL_BOOL_CONCEPT SameFloatScalar =
    nbl::hlsl::concepts::FloatingPointScalar<T> && nbl::hlsl::is_same_v<T, U>;

// TIP: DXC's SPIR-V backend only accepts `static_assert` inside a `struct` body
// (not at file/namespace or function scope). Non-template structs are checked immediately!
struct Example1Tests
{
    static_assert(ArithmeticScalar<float>,      "float is arithmetic");
    static_assert(ArithmeticScalar<int>,        "int is arithmetic");
    static_assert(!ArithmeticScalar<float3>,    "float3 is a vector, not scalar");
    static_assert(SameFloatScalar<float>,       "U defaults to T");
    static_assert(!SameFloatScalar<float, int>, "float != int");
};

// ============================================================================
// EXAMPLE 2: One-Liner Expression Concepts (`NBL_VALID_EXPRESSION`)
//
// Use `NBL_VALID_EXPRESSION(Name, (TypeParam1)(TypeParam2)..., expr)` when you
// only need to check whether a single expression is well-formed.
// Note: creates `namespace impl { struct Name ... }` in the enclosing scope.
// ============================================================================
NBL_VALID_EXPRESSION(
    Addable,
    (T)(U),
    ::nbl::hlsl::experimental::declval<T>() + ::nbl::hlsl::experimental::declval<U>()
);

struct NotAddable { float x; };

struct Example2Tests
{
    static_assert(Addable<float, float>,            "float + float is valid");
    static_assert(Addable<float3, float3>,          "float3 + float3 is valid");
    static_assert(!Addable<NotAddable, NotAddable>, "NotAddable has no operator+");
};

// ============================================================================
// EXAMPLE 3: Full Structural Concepts (`NBL_CONCEPT_BEGIN` / `NBL_CONCEPT_END`)
//
// Recipe (follow this exact order!):
//   1. #define NBL_CONCEPT_NAME           <ConceptName>
//   2. #define NBL_CONCEPT_TPLT_PRM_KINDS (kind0)(kind1)...     // Boost.PP seq
//   3. #define NBL_CONCEPT_TPLT_PRM_NAMES (name0)(name1)...     // Boost.PP seq
//   4. #define NBL_CONCEPT_PARAM_0        (varName, varType)    // up to 32 params
//   5. NBL_CONCEPT_BEGIN(N)                                     // N = param count
//   6. #define varName NBL_CONCEPT_PARAM_T NBL_CONCEPT_PARAM_0  // MUST be AFTER BEGIN!
//   7. NBL_CONCEPT_END( ((REQ_KIND)(args...)) ... );
//   8. #undef each local param macro, then #include <nbl/builtin/hlsl/concepts/__end.hlsl>
//
// Below are 3 real concepts taken verbatim from Nabla's HLSL library, together
// demonstrating all 4 requirement kinds:
//   - NBL_CONCEPT_REQ_EXPR                (3a: SampleWithPDF)
//   - NBL_CONCEPT_REQ_TYPE                (3b: BasicSampler)
//   - NBL_CONCEPT_REQ_EXPR_RET_TYPE       (3b: BasicSampler, 3c: FuncOneArg)
//   - NBL_CONCEPT_REQ_TYPE_ALIAS_CONCEPT  (3c: FuncOneArg)
// ============================================================================

// --- 3a. `SampleWithPDF` (verbatim from `nbl/builtin/hlsl/sampling/concepts.hlsl`) ---
// Checks that a Monte Carlo sample bundles a value with its PDF (ignoring return types).
#define NBL_CONCEPT_NAME SampleWithPDF
#define NBL_CONCEPT_TPLT_PRM_KINDS (typename)
#define NBL_CONCEPT_TPLT_PRM_NAMES (T)
#define NBL_CONCEPT_PARAM_0 (s, T)
NBL_CONCEPT_BEGIN(1)
#define s NBL_CONCEPT_PARAM_T NBL_CONCEPT_PARAM_0
NBL_CONCEPT_END(
    // Requirement kind 1: Expression is well-formed (any return type).
    ((NBL_CONCEPT_REQ_EXPR)(s.pdf()))
    ((NBL_CONCEPT_REQ_EXPR)(s.value()))
);
#undef s
#include <nbl/builtin/hlsl/concepts/__end.hlsl>

// --- 3b. `BasicSampler` (verbatim from `nbl/builtin/hlsl/sampling/concepts.hlsl`) ---
// Maps domain_type -> codomain_type via `generate(u)`.
// Note: We name the local param `_sampler` because `sampler` is a reserved HLSL keyword.
#define NBL_CONCEPT_NAME BasicSampler
#define NBL_CONCEPT_TPLT_PRM_KINDS (typename)
#define NBL_CONCEPT_TPLT_PRM_NAMES (T)
#define NBL_CONCEPT_PARAM_0 (_sampler, T)
#define NBL_CONCEPT_PARAM_1 (u, typename T::domain_type)
NBL_CONCEPT_BEGIN(2)
#define _sampler NBL_CONCEPT_PARAM_T NBL_CONCEPT_PARAM_0
#define u        NBL_CONCEPT_PARAM_T NBL_CONCEPT_PARAM_1
NBL_CONCEPT_END(
    // Requirement kind 2: Nested type alias exists.
    //   DO NOT write `typename` here — the macro prepends it for you.
    ((NBL_CONCEPT_REQ_TYPE)(T::domain_type))
    ((NBL_CONCEPT_REQ_TYPE)(T::codomain_type))

    // Requirement kind 3: Expression is well-formed AND its return type satisfies a trait/concept.
    //   CRITICAL: Wrap the expression in parentheses `(expr)` because the macro expands `decltype E`!
    ((NBL_CONCEPT_REQ_EXPR_RET_TYPE)((_sampler.generate(u)), ::nbl::hlsl::is_same_v, typename T::codomain_type))
);
#undef u
#undef _sampler
#include <nbl/builtin/hlsl/concepts/__end.hlsl>

// --- 3c. `FuncOneArg` (verbatim from `nbl/builtin/hlsl/math/quadrature/adaptive_simpson.hlsl`) ---
// A 1D real-valued integrand `F` callable with a floating-point scalar `T`.
#define NBL_CONCEPT_NAME FuncOneArg
#define NBL_CONCEPT_TPLT_PRM_KINDS (typename)(typename)
#define NBL_CONCEPT_TPLT_PRM_NAMES (F)(T)
#define NBL_CONCEPT_PARAM_0 (func, F)
#define NBL_CONCEPT_PARAM_1 (x, T)
NBL_CONCEPT_BEGIN(2)
#define func NBL_CONCEPT_PARAM_T NBL_CONCEPT_PARAM_0
#define x    NBL_CONCEPT_PARAM_T NBL_CONCEPT_PARAM_1
NBL_CONCEPT_END(
    // Requirement kind 4: Another concept/trait holds on a type.
    //   (When passing a dependent type like `T::scalar_type`, DO write `typename` here.)
    ((NBL_CONCEPT_REQ_TYPE_ALIAS_CONCEPT)(::nbl::hlsl::concepts::FloatingPointScalar, T))
    ((NBL_CONCEPT_REQ_EXPR_RET_TYPE)((func(x)), ::nbl::hlsl::is_same_v, T))
);
#undef x
#undef func
#include <nbl/builtin/hlsl/concepts/__end.hlsl>

// Test types for Example 3:
struct DirectionSample
{
    float3 dir;
    float p;
    float3 value() { return dir; }
    float pdf()    { return p; }
};
struct SampleWithoutPdf { float3 value() { return float3(0, 0, 1); } };

struct UniformHemisphereSampler
{
    using domain_type = float2;
    using codomain_type = float3;

    float3 generate(float2 u)
    {
        float z = u.x;
        float r = sqrt(max(0.0, 1.0 - z * z));
        float phi = 6.2831853 * u.y;
        return float3(r * cos(phi), r * sin(phi), z);
    }
};
struct MissingDomainSampler       { using codomain_type = float3; float3 generate(float2 u) { return float3(0, 0, 1); } };
struct WrongGenerateReturnSampler { using domain_type = float2; using codomain_type = float3; float2 generate(float2 u) { return u; } };

struct SquareIntegrand
{
    float operator()(float x) { return x * x; }
};

struct Example3Tests
{
    static_assert(SampleWithPDF<DirectionSample>,            "DirectionSample has value() and pdf()");
    static_assert(!SampleWithPDF<SampleWithoutPdf>,          "fails NBL_CONCEPT_REQ_EXPR: missing pdf()");

    static_assert(BasicSampler<UniformHemisphereSampler>,    "satisfies BasicSampler");
    static_assert(!BasicSampler<MissingDomainSampler>,       "fails NBL_CONCEPT_REQ_TYPE: missing domain_type");
    static_assert(!BasicSampler<WrongGenerateReturnSampler>, "fails NBL_CONCEPT_REQ_EXPR_RET_TYPE: float2 != float3");

    static_assert(FuncOneArg<SquareIntegrand, float>,        "satisfies FuncOneArg<SquareIntegrand, float>");
    static_assert(!FuncOneArg<SquareIntegrand, int>,         "fails NBL_CONCEPT_REQ_TYPE_ALIAS_CONCEPT: int != float");
    static_assert(!FuncOneArg<SquareIntegrand, float3>,      "fails NBL_CONCEPT_REQ_TYPE_ALIAS_CONCEPT: float3 != scalar");
};

// ============================================================================
// EXAMPLE 4: Checking Static Methods, Static Constants, Fields, & `operator()`
//
// (Tutorial-only concept) Everything that can be written as an expression can
// be checked with `NBL_CONCEPT_REQ_EXPR_RET_TYPE`:
//   - Static factory:  T::create(r)
//   - Static constant: uint32_t(T::MaxMarchSteps)
//   - Data member:     sdf.boundingRadius  (single parens -> decltype == float)
//   - Call operator:   sdf(p)              (signed distance at point p)
// ============================================================================
#define NBL_CONCEPT_NAME SignedDistanceField
#define NBL_CONCEPT_TPLT_PRM_KINDS (typename)
#define NBL_CONCEPT_TPLT_PRM_NAMES (T)
#define NBL_CONCEPT_PARAM_0 (sdf, T)
#define NBL_CONCEPT_PARAM_1 (r, float)
#define NBL_CONCEPT_PARAM_2 (p, float3)
NBL_CONCEPT_BEGIN(3)
#define sdf NBL_CONCEPT_PARAM_T NBL_CONCEPT_PARAM_0
#define r   NBL_CONCEPT_PARAM_T NBL_CONCEPT_PARAM_1
#define p   NBL_CONCEPT_PARAM_T NBL_CONCEPT_PARAM_2
NBL_CONCEPT_END(
    ((NBL_CONCEPT_REQ_EXPR_RET_TYPE)((T::create(r)),               ::nbl::hlsl::is_same_v, T))
    ((NBL_CONCEPT_REQ_EXPR_RET_TYPE)((uint32_t(T::MaxMarchSteps)), ::nbl::hlsl::is_same_v, uint32_t))
    ((NBL_CONCEPT_REQ_EXPR_RET_TYPE)((sdf.boundingRadius),         ::nbl::hlsl::is_same_v, float))
    ((NBL_CONCEPT_REQ_EXPR_RET_TYPE)((sdf(p)),                     ::nbl::hlsl::is_same_v, float))
);
#undef p
#undef r
#undef sdf
#include <nbl/builtin/hlsl/concepts/__end.hlsl>

struct SphereSDF
{
    NBL_CONSTEXPR_STATIC_INLINE uint32_t MaxMarchSteps = 64u;
    float boundingRadius;

    static SphereSDF create(float r) { SphereSDF s; s.boundingRadius = r; return s; }
    float operator()(float3 p) { return length(p) - boundingRadius; }
};

struct Example4Tests
{
    static_assert(SignedDistanceField<SphereSDF>,                "SphereSDF satisfies SignedDistanceField");
    static_assert(!SignedDistanceField<UniformHemisphereSampler>, "UniformHemisphereSampler lacks SDF members");
};

// ============================================================================
// EXAMPLE 5: Extending / Refining an Existing Concept (Concept Inheritance)
//
// Extends Example 4's `SignedDistanceField`:
// Put `((NBL_CONCEPT_REQ_TYPE_ALIAS_CONCEPT)(SignedDistanceField, T))` in
// NBL_CONCEPT_END to require everything from `SignedDistanceField` plus `normal(p)`.
// ============================================================================
#define NBL_CONCEPT_NAME DifferentiableSDF
#define NBL_CONCEPT_TPLT_PRM_KINDS (typename)
#define NBL_CONCEPT_TPLT_PRM_NAMES (T)
#define NBL_CONCEPT_PARAM_0 (sdf, T)
#define NBL_CONCEPT_PARAM_1 (p, float3)
NBL_CONCEPT_BEGIN(2)
#define sdf NBL_CONCEPT_PARAM_T NBL_CONCEPT_PARAM_0
#define p   NBL_CONCEPT_PARAM_T NBL_CONCEPT_PARAM_1
NBL_CONCEPT_END(
    ((NBL_CONCEPT_REQ_TYPE_ALIAS_CONCEPT)(SignedDistanceField, T))
    ((NBL_CONCEPT_REQ_EXPR_RET_TYPE)((sdf.normal(p)), ::nbl::hlsl::is_same_v, float3))
);
#undef p
#undef sdf
#include <nbl/builtin/hlsl/concepts/__end.hlsl>

struct AnalyticSphereSDF
{
    NBL_CONSTEXPR_STATIC_INLINE uint32_t MaxMarchSteps = 64u;
    float boundingRadius;

    static AnalyticSphereSDF create(float r) { AnalyticSphereSDF s; s.boundingRadius = r; return s; }
    float operator()(float3 p) { return length(p) - boundingRadius; }
    float3 normal(float3 p)    { return normalize(p); }
};
struct NormalOnlySDF
{
    float3 normal(float3 p) { return normalize(p); }
};

struct Example5Tests
{
    static_assert(DifferentiableSDF<AnalyticSphereSDF>, "satisfies SignedDistanceField + normal()");
    static_assert(!DifferentiableSDF<SphereSDF>,        "satisfies base concept, but lacks normal()");
    static_assert(!DifferentiableSDF<NormalOnlySDF>,    "has normal(), but fails base SignedDistanceField");
    // Try uncommenting to watch a concept check fail at compile time:
    // static_assert(DifferentiableSDF<SphereSDF>, "Expected failure: SphereSDF lacks normal()");
};

// ============================================================================
// EXAMPLE 6: Multi-Parameter Concepts, Non-Type Template Params & Template Methods
//
// `StorableImage` (verbatim from `nbl/builtin/hlsl/concepts/accessors/storable_image.hlsl`):
// - List multiple template params as Boost.PP sequences: (typename)(typename)(int32_t)(int32_t)
// - Parameter types with commas (`vector<uint16_t, Dims>`) work inside NBL_CONCEPT_PARAM_*
//   because `NBL_CONCEPT_PARAM_T(ID, ...)` is variadic.
// - Use `.template method<...>(...)` when checking a templated member function.
// ============================================================================
#define NBL_CONCEPT_NAME StorableImage
#define NBL_CONCEPT_TPLT_PRM_KINDS (typename)(typename)(int32_t)(int32_t)
#define NBL_CONCEPT_TPLT_PRM_NAMES (U)(T)(Dims)(Components)
#define NBL_CONCEPT_PARAM_0 (a, U)
#define NBL_CONCEPT_PARAM_1 (uv, vector<uint16_t, Dims>)
#define NBL_CONCEPT_PARAM_2 (layer, uint16_t)
#define NBL_CONCEPT_PARAM_3 (data, vector<T, Components>)
NBL_CONCEPT_BEGIN(4)
#define a     NBL_CONCEPT_PARAM_T NBL_CONCEPT_PARAM_0
#define uv    NBL_CONCEPT_PARAM_T NBL_CONCEPT_PARAM_1
#define layer NBL_CONCEPT_PARAM_T NBL_CONCEPT_PARAM_2
#define data  NBL_CONCEPT_PARAM_T NBL_CONCEPT_PARAM_3
NBL_CONCEPT_END(
    ((NBL_CONCEPT_REQ_EXPR)(a.template set<T, Dims>(uv, layer, data)))
);
#undef data
#undef layer
#undef uv
#undef a
#include <nbl/builtin/hlsl/concepts/__end.hlsl>

struct RGBA32FImage2D
{
    template<typename T, int32_t Dims NBL_FUNC_REQUIRES(::nbl::hlsl::is_same_v<T, float> && Dims == 2)
    void set(vector<uint16_t, Dims> uv, uint16_t layer, vector<T, 4> data) {}
};

struct Example6Tests
{
    static_assert(StorableImage<RGBA32FImage2D, float, 2, 4>,  "matches 2D RGBA float image");
    static_assert(!StorableImage<RGBA32FImage2D, float, 3, 4>, "fails for Dims=3");
    static_assert(!StorableImage<RGBA32FImage2D, int, 2, 4>,   "fails for T=int");
    static_assert(!StorableImage<RGBA32FImage2D, float, 2, 3>, "fails for Components=3");
};

} // namespace my_concepts

[numthreads(1, 1, 1)]
void main() {}
