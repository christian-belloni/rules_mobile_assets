"""Analysis tests for the asset rules' output paths and action graph."""

load("@rules_testing//lib:analysis_test.bzl", "analysis_test", "test_suite")
load(
    "@rules_mobile_assets//mobile_assets:providers.bzl",
    "ColorResourceProvider",
    "ImageResourceProvider",
    "LocalizationProvider",
    "LocalizationResourceProvider",
    "SharedAssetProvider",
)

def _ios_test(env, target):
    subject = env.expect.that_target(target)
    subject.default_outputs().contains_at_least([
        "tests/analysis/ios_subject/Resources.xcassets/Contents.json",
        "tests/analysis/ios_subject/Resources.xcassets/AppIcon.appiconset/Contents.json",
        "tests/analysis/ios_subject/Resources.xcassets/base.imageset/Contents.json",
        "tests/analysis/ios_subject/Resources.xcassets/brand.colorset/Contents.json",
        "tests/analysis/ios_subject/Localizations/en.lproj/Localizable.strings",
        "tests/analysis/ios_subject/Localizations/fr.lproj/Localizable.strings",
        "tests/analysis/ios_subject/Localizations/it.lproj/Localizable.strings",
    ])
    subject.action_named("GenerateIcon").mnemonic().equals("GenerateIcon")
    subject.action_named("CopyFile").mnemonic().equals("CopyFile")
    subject.action_generating(
        "tests/analysis/ios_subject/Resources.xcassets/base.imageset/base.png",
    ).mnemonic().equals("GenerateImage")

def _android_test(env, target):
    subject = env.expect.that_target(target)
    subject.default_outputs().contains_at_least([
        "tests/analysis/android_subject/res/values/colors.xml",
        "tests/analysis/android_subject/res/values-night/colors.xml",
        "tests/analysis/android_subject/res/values-en/lang.xml",
        "tests/analysis/android_subject/res/values-fr/lang.xml",
        "tests/analysis/android_subject/res/values-it/lang.xml",
        "tests/analysis/android_subject/res/drawable/base.png",
        "tests/analysis/android_subject/res/drawable-night/base.png",
        "tests/analysis/android_subject/res/mipmap-mdpi/ic_launcher.webp",
    ])
    subject.action_generating(
        "tests/analysis/android_subject/res/mipmap-mdpi/ic_launcher.webp",
    ).mnemonic().equals("GenerateIcon")
    subject.action_generating(
        "tests/analysis/android_subject/res/drawable/base.png",
    ).mnemonic().equals("GenerateImage")

def _duplicate_images_test(env, target):
    messages = "\n".join([
        cause.message
        for cause in target[AnalysisFailureInfo].causes.to_list()
    ])
    env.expect.that_str(messages).contains("duplicate image output")

def failure_test_suite(name):
    analysis_test(
        name = name + "_duplicate_images",
        impl = _duplicate_images_test,
        target = ":duplicate_images_subject",
        expect_failure = True,
    )
    test_suite(name = name)

def _manifest_test(env, target):
    subject = env.expect.that_target(target)
    subject.has_provider(SharedAssetProvider)
    resources = target[SharedAssetProvider]
    env.expect.that_str(resources.app_icon.basename).equals("icon.svg")
    env.expect.that_collection([
        image[ImageResourceProvider].name
        for image in resources.images
    ]).contains_exactly(["logo"])
    env.expect.that_collection([
        color[ColorResourceProvider].name
        for color in resources.colors
    ]).contains_exactly(["brand", "plain"])
    env.expect.that_collection([
        localization[LocalizationResourceProvider].key
        for localization in resources.strings[LocalizationProvider].localizations
    ]).contains_exactly(["farewell", "greeting"])

def manifest_assets_test_suite(name):
    analysis_test(
        name = name + "_provider",
        impl = _manifest_test,
        target = "@test_assets//:assets",
    )
    test_suite(name = name)

def _swift_constants_test(env, target):
    env.expect.that_target(target).default_outputs().contains_exactly([
        "tests/analysis/swift_constants_subject/GenColor.swift",
        "tests/analysis/swift_constants_subject/GenImage.swift",
        "tests/analysis/swift_constants_subject/GenString.swift",
    ])

def swift_constants_test_suite(name):
    analysis_test(
        name = name + "_outputs",
        impl = _swift_constants_test,
        target = ":swift_constants_subject",
    )
    test_suite(name = name)

def ios_assets_test_suite(name):
    analysis_test(
        name = name + "_outputs",
        impl = _ios_test,
        target = ":ios_subject",
    )
    test_suite(name = name)

def android_assets_test_suite(name):
    analysis_test(
        name = name + "_outputs",
        impl = _android_test,
        target = ":android_subject",
    )
    test_suite(name = name)
