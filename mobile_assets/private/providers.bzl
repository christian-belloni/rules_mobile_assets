SharedAssetProvider = provider(doc = "Shared assets info", fields = {
    "app_icon": "App icon file",
    "images": "Image resource targets",
    "strings": "Localization collection target",
    "colors": "Color resource targets",
    "others": "Other asset files",
})

ImageResourceProvider = provider(doc = "Image resource", fields = {
    "name": "Resource name",
    "base_image": "Base image file",
    "dark_theme": "Dark theme image file",
})

ColorProvider = provider(doc = "Color definition", fields = {
    "alpha": "color alpha",
    "red": "color red",
    "green": "color green",
    "blue": "color blue",
})

ColorResourceProvider = provider(doc = "Color resource definition", fields = {
    "name": "Color name",
    "base": "Base color",
    "dark": "Dark theme color",
})

LocalizationProvider = provider(doc = "Localization collection", fields = {
    "base_language": "Base language",
    "localizations": "Localizations",
})

LocalizationResourceProvider = provider(doc = "Localizable string definition", fields = {
    "key": "Resource key",
    "values": "Key value pair of language-localization",
})
