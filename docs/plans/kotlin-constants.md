# Kotlin asset constants (parked)

Status: parked, ready to implement.
Decisions below were confirmed in conversation.

## Goal

Generate Kotlin sources from a `SharedAssetProvider`: one class per asset
category (colors, strings, images) carrying Android resource ids, with
`Context`-based resolution for theme and locale.

## Confirmed decisions

- Android platform APIs only (`Context.getColor` needs minSdk 23,
  `getDrawable` needs 21).
- Unknown locales are left to Android's normal resource resolution; no
  explicit base-language fallback in generated code.
- Compose helpers are generated only when `compose = True`.
- Generated files are declared under `<target>/`, so several generator
  instances can live in one package.

## Generated files

For `kotlin_asset_constants(name = "MobileAssets", prefix = "Gen", ...)`:

```
bazel-bin/.../MobileAssets/GenColor.kt
bazel-bin/.../MobileAssets/GenString.kt
bazel-bin/.../MobileAssets/GenImage.kt
bazel-bin/.../MobileAssets/GenTheme.kt
bazel-bin/.../MobileAssets/GenContext.kt   # internal shared resolver
```

- One `enum class` per category, entries in `UPPER_SNAKE(key)` order with a
  generation-time failure on case collisions. Each entry carries
  `key: String` and `resId: Int`.
- Empty categories are omitted (Kotlin has no empty enum).
- `GenTheme.kt` / `GenContext.kt` are emitted only when at least one category
  exists.
- All outputs belong to one rule instance and are passed together:
  `srcs = [":MobileAssets"]`.

## Generated API

```kotlin
// GenColor.kt
public enum class GenColor(public val key: String, public val resId: Int) {
    BRAND("brand", R.color.brand),
    PLAIN("plain", R.color.plain);

    public fun resolve(context: Context, theme: GenTheme? = null): Int =
        GenContext.resolve(context, theme, null).getColor(resId)

    @Composable // only when compose = True
    public fun resolve(theme: GenTheme? = null): Int =
        resolve(LocalContext.current, theme)
}

// GenString.kt
public enum class GenString(public val key: String, public val resId: Int) {
    FAREWELL("farewell", R.string.farewell),
    GREETING("greeting", R.string.greeting);

    public fun resolve(
        context: Context,
        theme: GenTheme? = null,
        locale: Locale? = null,
    ): String = GenContext.resolve(context, theme, locale).getString(resId)

    @Composable // only when compose = True
    public fun resolve(theme: GenTheme? = null, locale: Locale? = null): String =
        resolve(LocalContext.current, theme, locale)
}

// GenImage.kt
public enum class GenImage(public val key: String, public val resId: Int) {
    LOGO("logo", R.drawable.logo);

    public fun resolve(context: Context, theme: GenTheme? = null): Drawable? =
        GenContext.resolve(context, theme, null).getDrawable(resId)

    @Composable // only when compose = True
    public fun resolve(theme: GenTheme? = null): Drawable? =
        resolve(LocalContext.current, theme)
}

// GenTheme.kt
public enum class GenTheme { LIGHT, DARK }

// GenContext.kt
internal object GenContext {
    fun resolve(context: Context, theme: GenTheme?, locale: Locale?): Context {
        val config = Configuration(context.resources.configuration)
        if (theme != null) {
            config.uiMode =
                (config.uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or
                when (theme) {
                    GenTheme.LIGHT -> Configuration.UI_MODE_NIGHT_NO
                    GenTheme.DARK -> Configuration.UI_MODE_NIGHT_YES
                }
        }
        if (locale != null) config.setLocale(locale)
        return context.createConfigurationContext(config)
    }
}
```

## Rule API

```starlark
kotlin_asset_constants(
    name = "MobileAssets",
    resources = "//assets:shared",
    package_name = "com.example.assets",
    resource_class = "com.example.assets.R",
    prefix = "Gen",
    compose = False,
)
```

- `resources`: mandatory `SharedAssetProvider`.
- `package_name`: Kotlin package of the generated file.
- `resource_class`: fully qualified `R` class; no reliable default.
- `prefix`: class-name prefix, default `Gen`.
- `compose`: emit `@Composable` overloads, default `False`.

## Files to add

- `mobile_assets/constants.bzl`: public re-export.
- `mobile_assets/private/kotlin_constants.bzl`: rule implementation and
  source rendering. Pure helpers (`_enum_name`, `_render_color`, ...) stay
  separate so they can be tested.
- Tests under `tests/constants/`:
  - golden Kotlin text for the `tests/manifest/data` fixture,
  - analysis test for output paths (`<target>/GenColor.kt`, ...),
  - `compose = True` variant.
- `e2e/consumer`: wire the generated sources into an Android target.

## Implementation steps

1. Add `kotlin_asset_constants` rule with the attrs above; declare outputs
   under `<ctx.attr.name>/`.
2. Render each category from the provider:
   - colors: `ColorResourceProvider.name` + `R.color.<name>`,
   - strings: `LocalizationResourceProvider.key` + `R.string.<key>`,
   - images: `ImageResourceProvider.name` + `R.drawable.<name>`.
3. Enum-name sanitizer: uppercase, replace invalid characters, fail on
   duplicates with both keys in the message.
4. Compose overloads behind the attr.
5. Tests and e2e integration.
6. Docs: `docs/extending.md` codegen section, README planned-features
   checkbox, CHANGELOG entry.

## Acceptance criteria

- Generated Kotlin compiles in the e2e Android target.
- Golden text is byte-stable for the fixture.
- A manifest with a color and a string of the same name generates distinct
  enum entries in different classes.
- `compose = False` output has no Compose imports.
- Outputs never collide when two generator instances share a package.

## Notes and risks

- The generated sources must be compiled in the same module as the generated
  `resource_files` so `R` is in scope; with non-transitive R classes this is
  the `android_library` that owns the resources.
- `createConfigurationContext` allocates; callers in hot paths should
  `remember(context, theme, locale) { ... }`.
- Theme overrides affect resource lookups, not Compose's `LocalConfiguration`.
- The Compose compiler plugin and `androidx.compose.runtime`/`ui` are the
  consumer's responsibility.
- Android resource names must be lowercase; the Android renderer should
  validate them independently of this feature.

## Out of scope

- Swift constant generation.
- Plurals and formatted strings.
- Default-language fallback in generated code (left to Android).
