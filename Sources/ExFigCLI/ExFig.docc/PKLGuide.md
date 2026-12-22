# PKL Configuration Guide

PKL (Programmable, Scalable, Safe) is ExFig's configuration language, replacing YAML in v2.0. PKL provides native configuration inheritance via `amends`, type safety, and IDE support.

@Metadata {
    @PageImage(purpose: icon, source: "pkl-icon", alt: "PKL configuration guide")
    @PageColor(purple)
    @TitleHeading("Advanced")
}

## Installation

PKL CLI is required to run ExFig. Install via mise:

```bash
mise use pkl
```

Or manually from [pkl.dev](https://pkl.dev):

```bash
# macOS (Apple Silicon)
curl -L https://github.com/apple/pkl/releases/download/0.30.2/pkl-macos-aarch64.gz | gunzip > /usr/local/bin/pkl
chmod +x /usr/local/bin/pkl

# macOS (Intel)
curl -L https://github.com/apple/pkl/releases/download/0.30.2/pkl-macos-amd64.gz | gunzip > /usr/local/bin/pkl
chmod +x /usr/local/bin/pkl

# Linux
curl -L https://github.com/apple/pkl/releases/download/0.30.2/pkl-linux-amd64.gz | gunzip > /usr/local/bin/pkl
chmod +x /usr/local/bin/pkl
```

Verify installation:

```bash
pkl --version
```

## Basic Configuration

Create `exfig.pkl` in your project root:

```pkl showLineNumbers
amends "exfig:/ExFig.pkl"

import "exfig:/iOS.pkl"

ios = new iOS.iOSConfig {
  xcodeprojPath = "MyApp.xcodeproj"
  target = "MyApp"
  xcassetsPath = "MyApp/Resources/Assets.xcassets"
  xcassetsInMainBundle = true

  colors = new Listing {
    new iOS.ColorsEntry {
      tokensFileId = "YOUR_TOKENS_FILE_ID"
      tokensCollectionName = "Design Tokens"
      lightModeName = "Light"
      darkModeName = "Dark"
      useColorAssets = true
      assetsFolder = "Colors"
      nameStyle = "camelCase"
      colorSwift = "MyApp/Generated/UIColor+Generated.swift"
      swiftuiColorSwift = "MyApp/Generated/Color+Generated.swift"
    }
  }
}
```

Run ExFig:

```bash
exfig colors -i exfig.pkl
```

The `exfig:` URIs name the schemas in the ExFig that evaluates the config.
The config contains no ExFig version, and an ExFig update also updates the schemas.
The `exfig:` scheme needs an ExFig version later than 3.7.1.

To keep one schema version, use the package URI of a release:

```pkl
amends "package://github.com/DesignPipe/exfig/releases/download/v3.7.1/exfig@3.7.1#/ExFig.pkl"
```

## Configuration Inheritance

PKL's `amends` keyword enables configuration inheritance. Create a base config that can be shared across projects:

### Base Configuration (base.pkl)

```pkl showLineNumbers
amends "exfig:/ExFig.pkl"

import "exfig:/Common.pkl"
import "exfig:/Figma.pkl"

figma = new Figma.FigmaConfig {
  lightFileId = "YOUR_DESIGN_SYSTEM_FILE"
  darkFileId = "YOUR_DESIGN_SYSTEM_DARK_FILE"
  timeout = 60.0
}

common = new Common.CommonConfig {
  cache = new Common.Cache {
    enabled = true
  }
  variablesColors = new Common.VariablesColors {
    tokensFileId = "YOUR_TOKENS_FILE"
    tokensCollectionName = "Design System"
    lightModeName = "Light"
    darkModeName = "Dark"
    lightHCModeName = "Light HC"
    darkHCModeName = "Dark HC"
  }
  icons = new Common.Icons {
    figmaFrameName = "Icons/24"
  }
  images = new Common.Images {
    figmaFrameName = "Illustrations"
  }
}
```

### Project Configuration (project-ios.pkl)

```pkl showLineNumbers
amends "base.pkl"

import "exfig:/iOS.pkl"

ios = new iOS.iOSConfig {
  xcodeprojPath = "ProjectA.xcodeproj"
  target = "ProjectA"
  xcassetsPath = "ProjectA/Assets.xcassets"
  xcassetsInMainBundle = true

  colors = new Listing {
    new iOS.ColorsEntry {
      // common.variablesColors comes from base.pkl
      tokensFileId = module.common.variablesColors.tokensFileId
      tokensCollectionName = module.common.variablesColors.tokensCollectionName
      lightModeName = module.common.variablesColors.lightModeName
      darkModeName = module.common.variablesColors.darkModeName
      useColorAssets = true
      assetsFolder = "Colors"
      nameStyle = "camelCase"
      colorSwift = "ProjectA/Generated/UIColor+Colors.swift"
      swiftuiColorSwift = "ProjectA/Generated/Color+Colors.swift"
    }
  }

  icons = new Listing {
    new iOS.IconsEntry {
      // figmaFrameName comes from common.icons (inherited from base.pkl)
      format = "pdf"
      assetsFolder = "Icons"
      nameStyle = "camelCase"
      renderMode = "template"
    }
  }
}
```

The project config inherits `common`, but a colors entry does not inherit its source.
The entry refers to the values of `common.variablesColors` through `module.common`.

## Platform Configurations

### iOS

```pkl
ios = new iOS.iOSConfig {
  // Required
  xcodeprojPath = "MyApp.xcodeproj"    // Path to Xcode project
  target = "MyApp"                      // Xcode target name
  xcassetsPath = "MyApp/Assets.xcassets"
  xcassetsInMainBundle = true           // true if assets in main bundle

  // Optional
  xcassetsInSwiftPackage = false        // true if assets in SPM package
  resourceBundleNames = new Listing { "MyAppResources" }
  addObjcAttribute = false              // Add @objc to extensions
  templatesPath = "Templates/"          // Custom Stencil templates

  // Colors
  colors = new Listing {
    new iOS.ColorsEntry {
      tokensFileId = "YOUR_TOKENS_FILE_ID"
      tokensCollectionName = "Design Tokens"
      lightModeName = "Light"
      darkModeName = "Dark"
      useColorAssets = true
      assetsFolder = "Colors"
      nameStyle = "camelCase"
      groupUsingNamespace = false
      colorSwift = "Generated/UIColor+Colors.swift"
      swiftuiColorSwift = "Generated/Color+Colors.swift"
      syncCodeSyntax = true
      codeSyntaxTemplate = "Color.{name}"
    }
  }

  // Icons
  icons = new Listing {
    new iOS.IconsEntry {
      figmaFrameName = "Icons"
      format = "pdf"                       // "pdf" | "svg"
      assetsFolder = "Icons"
      nameStyle = "camelCase"
      imageSwift = "Generated/UIImage+Icons.swift"
      swiftUIImageSwift = "Generated/Image+Icons.swift"
      codeConnectSwift = "Generated/Icons.figma.swift"
      renderMode = "template"              // "default" | "original" | "template"
      preservesVectorRepresentation = new Listing { "icon-chevron" }
    }
  }

  // Images
  images = new Listing {
    new iOS.ImagesEntry {
      figmaFrameName = "Illustrations"
      assetsFolder = "Images"
      nameStyle = "camelCase"
      scales = new Listing { 1.0; 2.0; 3.0 }
      sourceFormat = "svg"                 // "png" | "svg"
      outputFormat = "heic"                // "png" | "heic"
      heicOptions = new iOS.HeicOptions {
        encoding = "lossy"                 // "lossy" | "lossless"
        quality = 90
      }
      imageSwift = "Generated/UIImage+Images.swift"
      swiftUIImageSwift = "Generated/Image+Images.swift"
    }
  }

  // Typography
  typography = new iOS.Typography {
    fontSwift = "Generated/UIFont+Styles.swift"
    swiftUIFontSwift = "Generated/Font+Styles.swift"
    labelStyleSwift = "Generated/LabelStyle.swift"
    nameStyle = "camelCase"
    generateLabels = true
    labelsDirectory = "Generated/Labels/"
  }
}
```

### Android

```pkl
android = new Android.AndroidConfig {
  // Required
  mainRes = "app/src/main/res"

  // Optional
  resourcePackage = "com.example.app"
  mainSrc = "app/src/main/kotlin"
  templatesPath = "Templates/"

  // Colors
  colors = new Listing {
    new Android.ColorsEntry {
      tokensFileId = "YOUR_TOKENS_FILE_ID"
      tokensCollectionName = "Design Tokens"
      lightModeName = "Light"
      darkModeName = "Dark"
      xmlOutputFileName = "figma_colors.xml"
      xmlDisabled = false                  // Skip XML for Compose-only
      composePackageName = "com.example.app.ui.theme"
      colorKotlin = "app/src/main/kotlin/ui/theme/Colors.kt"
      themeAttributes = new Android.ThemeAttributes {
        enabled = true
        themeName = "Theme.MyApp"
        attrsFile = "values/attrs.xml"
        stylesFile = "values/styles.xml"
        stylesNightFile = "values-night/styles.xml"
        nameTransform = new Android.NameTransform {
          style = "PascalCase"
          prefix = "color"
          stripPrefixes = new Listing { "bg"; "text" }
        }
      }
    }
  }

  // Icons
  icons = new Listing {
    new Android.IconsEntry {
      figmaFrameName = "Icons"
      output = "app/src/main/res/drawable"
      composePackageName = "com.example.app.ui.icons"
      composeFormat = "imageVector"        // "resourceReference" | "imageVector"
      composeExtensionTarget = "AppIcons"
      nameStyle = "snake_case"
      pathPrecision = 4                    // 1-6, default 4
      strictPathValidation = true
    }
  }

  // Images
  images = new Listing {
    new Android.ImagesEntry {
      figmaFrameName = "Illustrations"
      output = "app/src/main/res/drawable"
      format = "webp"                      // "svg" | "png" | "webp"
      scales = new Listing { 1.0; 1.5; 2.0; 3.0; 4.0 }
      sourceFormat = "svg"
      webpOptions = new Common.WebpOptions {
        encoding = "lossy"
        quality = 85
      }
    }
  }

  // Typography
  typography = new Android.Typography {
    nameStyle = "camelCase"
    composePackageName = "com.example.app.ui.theme"
  }
}
```

### Flutter

```pkl
flutter = new Flutter.FlutterConfig {
  // Required
  output = "lib/generated"

  // Optional
  templatesPath = "Templates/"

  // Colors
  colors = new Listing {
    new Flutter.ColorsEntry {
      tokensFileId = "YOUR_TOKENS_FILE_ID"
      tokensCollectionName = "Design Tokens"
      lightModeName = "Light"
      darkModeName = "Dark"
      output = "lib/generated/colors.dart"
      className = "AppColors"
    }
  }

  // Icons
  icons = new Listing {
    new Flutter.IconsEntry {
      figmaFrameName = "Icons"
      output = "assets/icons"
      dartFile = "lib/generated/icons.dart"
      className = "AppIcons"
      nameStyle = "camelCase"
    }
  }

  // Images
  images = new Listing {
    new Flutter.ImagesEntry {
      figmaFrameName = "Illustrations"
      output = "assets/images"
      dartFile = "lib/generated/images.dart"
      className = "AppImages"
      scales = new Listing { 1.0; 2.0; 3.0 }
      format = "webp"                      // "svg" | "png" | "webp"
      sourceFormat = "svg"
      nameStyle = "camelCase"
    }
  }
}
```

### Web

```pkl
web = new Web.WebConfig {
  // Required
  output = "src/generated"

  // Optional
  templatesPath = "Templates/"

  // Colors
  colors = new Listing {
    new Web.ColorsEntry {
      tokensFileId = "YOUR_TOKENS_FILE_ID"
      tokensCollectionName = "Design Tokens"
      lightModeName = "Light"
      darkModeName = "Dark"
      outputDirectory = "src/generated/colors"
      cssFileName = "colors.css"
      tsFileName = "colors.ts"
      jsonFileName = "colors.json"
    }
  }

  // Icons
  icons = new Listing {
    new Web.IconsEntry {
      figmaFrameName = "Icons"
      outputDirectory = "src/generated/icons"
      svgDirectory = "public/icons"
      generateReactComponents = true
      iconSize = 24
      nameStyle = "PascalCase"
    }
  }

  // Images
  images = new Listing {
    new Web.ImagesEntry {
      figmaFrameName = "Illustrations"
      outputDirectory = "src/generated/images"
      assetsDirectory = "public/images"
      generateReactComponents = true
    }
  }
}
```

## Multiple Entries

Each asset type supports multiple configurations for different sources or outputs:

```pkl
ios = new iOS.iOSConfig {
  xcodeprojPath = "MyApp.xcodeproj"
  target = "MyApp"
  xcassetsPath = "MyApp/Assets.xcassets"
  xcassetsInMainBundle = true

  // Multiple color sources
  colors = new Listing {
    new iOS.ColorsEntry {
      tokensFileId = "file1"
      tokensCollectionName = "Brand Colors"
      lightModeName = "Light"
      useColorAssets = true
      assetsFolder = "BrandColors"
      nameStyle = "camelCase"
      colorSwift = "Generated/UIColor+Brand.swift"
    }
    new iOS.ColorsEntry {
      tokensFileId = "file2"
      tokensCollectionName = "System Colors"
      lightModeName = "Light"
      useColorAssets = true
      assetsFolder = "SystemColors"
      nameStyle = "camelCase"
      colorSwift = "Generated/UIColor+System.swift"
    }
  }

  // Multiple icon frames
  icons = new Listing {
    new iOS.IconsEntry {
      figmaFrameName = "Icons/16"
      format = "pdf"
      assetsFolder = "Icons/Small"
      nameStyle = "camelCase"
    }
    new iOS.IconsEntry {
      figmaFrameName = "Icons/24"
      format = "pdf"
      assetsFolder = "Icons/Medium"
      nameStyle = "camelCase"
    }
  }
}
```

## Entry-Level Overrides

Each entry can override platform-level paths and even use a different Figma file. This is useful when different icon sets or image groups come from separate Figma files or need different output locations.

Available override fields per platform:

| Platform | Override Fields                                         |
| -------- | ------------------------------------------------------- |
| iOS      | `figmaFileId`, `xcassetsPath`, `templatesPath`          |
| Android  | `figmaFileId`, `mainRes`, `mainSrc`, `templatesPath`    |
| Flutter  | `figmaFileId`, `templatesPath`                          |
| Web      | `figmaFileId`, `templatesPath`                          |

When an override is set on an entry, it takes priority over the platform-level value. When not set, the platform config value is used as fallback.

```pkl
ios = new iOS.iOSConfig {
  xcodeprojPath = "MyApp.xcodeproj"
  target = "MyApp"
  xcassetsPath = "MyApp/Assets.xcassets"       // Platform default
  xcassetsInMainBundle = true

  icons = new Listing {
    // Uses platform xcassetsPath ("MyApp/Assets.xcassets")
    new iOS.IconsEntry {
      format = "pdf"
      assetsFolder = "Icons"
      nameStyle = "camelCase"
    }
    // Overrides xcassetsPath and uses a separate Figma file
    new iOS.IconsEntry {
      figmaFileId = "brand-icons-figma-file"
      figmaFrameName = "BrandIcons"
      format = "svg"
      assetsFolder = "BrandIcons"
      nameStyle = "camelCase"
      xcassetsPath = "BrandKit/Assets.xcassets"
      templatesPath = "BrandKit/Templates"
    }
  }
}
```

## Common Settings

Share settings across platforms using `common`:

```pkl
common = new Common.CommonConfig {
  // Version tracking cache
  cache = new Common.Cache {
    enabled = true
    path = ".exfig-cache.json"
  }

  // Color source for `exfig download` and the MCP server.
  // `exfig colors` reads the source of each ColorsEntry.
  variablesColors = new Common.VariablesColors {
    tokensFileId = "YOUR_FILE_ID"
    tokensCollectionName = "Design Tokens"
    lightModeName = "Light"
    darkModeName = "Dark"
    lightHCModeName = "Light HC"
    darkHCModeName = "Dark HC"
    primitivesModeName = "Primitives"
  }

  // Shared icons settings
  icons = new Common.Icons {
    figmaFrameName = "Icons/24"
    // suffixDarkMode = new Common.SuffixDarkMode { suffix = "-dark" }
    strictPathValidation = true
  }

  // Shared images settings
  images = new Common.Images {
    figmaFrameName = "Illustrations"
    // suffixDarkMode = new Common.SuffixDarkMode { suffix = "-dark" }
  }

}
```

## Figma Settings

Configure Figma API access:

```pkl
figma = new Figma.FigmaConfig {
  lightFileId = "ABC123"           // Light mode file
  darkFileId = "DEF456"            // Dark mode file (optional)
  lightHighContrastFileId = "GHI789"
  darkHighContrastFileId = "JKL012"
  timeout = 60.0                     // Request timeout (seconds, default: 30)
  rateLimit = 25                   // API requests per minute (default: 10)
  maxRetries = 6                   // Retry attempts for failed requests (default: 4)
  concurrentDownloads = 50         // Concurrent CDN downloads, icons/images only (default: 20)
}
```

CLI flags (`--rate-limit`, `--max-retries`, `--concurrent-downloads`, `--timeout`) override these
PKL values per-run. CI-pinned values live in PKL; ad-hoc overrides go through CLI.

## Name Processing

Control how Figma names are transformed:

```pkl
colors = new Listing {
  new iOS.ColorsEntry {
    tokensFileId = "YOUR_TOKENS_FILE_ID"
    tokensCollectionName = "Design Tokens"
    lightModeName = "Light"
    darkModeName = "Dark"

    // Validate names match pattern
    nameValidateRegexp = "^(bg|text|border)-.*$"

    // Replace parts of names
    nameReplaceRegexp = "^(bg|text|border)-"  // Strips prefix
  }
}
```

### Name Styles

- `camelCase`: backgroundPrimary
- `PascalCase`: BackgroundPrimary
- `snake_case`: background_primary
- `SCREAMING_SNAKE_CASE`: BACKGROUND_PRIMARY
- `flatCase`: backgroundprimary

## Validation

Validate your config without running export:

```bash
pkl eval exfig.pkl
```

Check for type errors:

```bash
pkl eval --format json exfig.pkl | jq .
```

## IDE Support

pkl-lsp does not read `exfig:` URIs.
For completion in the editor, run `exfig schemas` and use `.exfig/schemas/ExFig.pkl`, or use a `package://` URI.

### VS Code

Install the [PKL extension](https://marketplace.visualstudio.com/items?itemName=apple.pkl-vscode) for:

- Syntax highlighting
- Type checking
- Auto-completion
- Go to definition

### IntelliJ IDEA

Install the PKL plugin from JetBrains Marketplace.

## Environment Variables

Use PKL's read function for environment variables:

```pkl
colors = new Listing {
  new iOS.ColorsEntry {
    tokensFileId = read("env:FIGMA_TOKENS_FILE_ID")
    // ...
  }
}
```

**Note:** `FIGMA_PERSONAL_TOKEN` is read from environment by ExFig CLI, not from PKL config.

## Troubleshooting

### "pkl: command not found"

Install PKL via mise:

```bash
mise use pkl
```

### "Cannot find module"

Make sure that the schema URI is correct:

```pkl
// Correct
amends "exfig:/ExFig.pkl"

// Wrong (no slash after the scheme)
amends "exfig:ExFig.pkl"
```

If the `pkl` CLI shows this error for an `exfig:` URI, start it with the ExFig reader:

```bash
pkl eval --external-module-reader 'exfig=exfig read' exfig.pkl
```

### Type errors

Check field names and types match the schema. Use IDE with PKL extension for real-time validation.

### "Expected a float, but got an integer"

Write a decimal point in the values of `timeout` and `scales`.
PKL accepts an integer in these fields, but ExFig cannot read it:

```pkl
timeout = 60.0
scales = new Listing { 1.0; 2.0; 3.0 }
```

## Resources

- [PKL Documentation](https://pkl-lang.org/main/current/index.html)
- [PKL Language Reference](https://pkl-lang.org/main/current/language-reference/index.html)
- [ExFig Schema Reference](https://github.com/DesignPipe/exfig/tree/main/Sources/ExFigCLI/Resources/Schemas)
