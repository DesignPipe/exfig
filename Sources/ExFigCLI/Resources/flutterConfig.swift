let flutterConfigFileContents = #"""
/// ExFig Flutter configuration.
amends ".exfig/schemas/ExFig.pkl"

import ".exfig/schemas/Figma.pkl"
import ".exfig/schemas/Batch.pkl"
import ".exfig/schemas/Common.pkl"
import ".exfig/schemas/Flutter.pkl"

figma = new Figma.FigmaConfig {
  // Identifier of the file containing light color palette, icons and light images.
  // Required for icons, images, typography export. Optional when using only variablesColors for colors.
  // To obtain a file id, open the file in the browser. The file id will be present in the URL after the word file and before the file name.
  lightFileId = "shPilWnVdJfo10YF12345"
  // [optional] Identifier of the file containing dark color palette and dark images.
  darkFileId = "KfF6DnJTWHGZzC912345"
  // [optional] Figma API request timeout. The default value is 30 (seconds).
  // If you have a lot of resources to export set this value to 60 or more to give Figma API more time to prepare resources for exporting.
  // timeout = 30.0
  // [optional] Maximum API requests per minute. CLI --rate-limit overrides. Default: 10.
  // rateLimit = 10
  // [optional] Maximum retry attempts for failed API requests. CLI --max-retries overrides. Default: 4.
  // maxRetries = 4
  // [optional] Maximum concurrent CDN downloads (icons/images only). CLI --concurrent-downloads overrides. Default: 20.
  // concurrentDownloads = 20
}

// [optional] Common export parameters
common = new Common.CommonConfig {
  // [optional]
  icons = new Common.Icons {
    // [optional] Name of the Figma's frame where icons components are located
    figmaFrameName = "Icons"
    // [optional] Name of the Figma page to filter icons by (useful when multiple pages share the same frame name)
    // figmaPageName = "Outlined"
    // [optional] RegExp pattern for icon name validation before exporting.
    // If a name contains "/" symbol it will be replaced by "_" before executing the RegExp.
    nameValidateRegexp = "^(ic)_(\\d\\d)_([a-z0-9_]+)$" // RegExp pattern for: ic_24_icon_name, ic_24_icon
    // [optional] RegExp pattern for replacing. Supports only $n
    nameReplaceRegexp = "icon_$2_$1"
    // [optional] Extract light and dark mode icons from the lightFileId using name suffix splitting
    // suffixDarkMode = new Common.SuffixDarkMode { suffix = "_dark" }
  }
  // [optional]
  images = new Common.Images {
    // [optional] Name of the Figma's frame where image components are located
    figmaFrameName = "Illustrations"
    // [optional] Name of the Figma page to filter images by (useful when multiple pages share the same frame name)
    // figmaPageName = "Marketing"
    // [optional] RegExp pattern for image name validation before exporting.
    // If a name contains "/" symbol it will be replaced by "_" before executing the RegExp.
    nameValidateRegexp = "^(img)_([a-z0-9_]+)$" // RegExp pattern for: img_image_name
    // [optional] RegExp pattern for replacing. Supports only $n
    nameReplaceRegexp = "image_$2"
    // [optional] Extract light and dark mode images from the lightFileId using name suffix splitting
    // suffixDarkMode = new Common.SuffixDarkMode { suffix = "_dark" }
  }
}

// Flutter export parameters
flutter = new Flutter.FlutterConfig {
  // Output directory for generated Dart files
  output = "./lib/generated"
  // [optional] Path to the Jinja2 templates used to generate code
  // templatesPath = "./Resources/Templates"

  // Parameters for exporting colors
  colors = new Listing {
    new Flutter.ColorsEntry {
      // Identifier of the Figma file containing the color variables
      tokensFileId = "shPilWnVdJfo10YF12345"
      // Name of the variables collection
      tokensCollectionName = "Base collection"
      // Name of the column containing light color variables
      lightModeName = "Light"
      // [optional] Name of the column containing dark color variables
      darkModeName = "Dark"
      // [optional] Name of the column containing light high contrast color variables
      // lightHCModeName = "Contrast Light"
      // [optional] Name of the column containing dark high contrast color variables
      // darkHCModeName = "Contrast Dark"
      // [optional] Name of the column containing color variables in the primitives table. Without it, ExFig uses the default values.
      // primitivesModeName = "Collection_1"
      // [optional] RegExp pattern for color name validation before exporting.
      // If a name contains "/" symbol it will be replaced by "_" before executing the RegExp.
      // nameValidateRegexp = "^([a-zA-Z_]+)$"
      // [optional] RegExp pattern for replacing. Supports only $n
      // nameReplaceRegexp = "color_$1"
      // Output filename for colors Dart file
      output = "colors.dart"
      // Class name for colors
      className = "AppColors"
    }
  }

  // Parameters for exporting icons
  icons = new Listing {
    new Flutter.IconsEntry {
      // Output directory for SVG icon files
      output = "assets/icons"
      // Dart file output
      dartFile = "icons.dart"
      // Class name for icons
      className = "AppIcons"
    }
  }

  // Parameters for exporting images
  images = new Listing {
    new Flutter.ImagesEntry {
      // Output directory for image files
      output = "assets/images"
      // Dart file output
      dartFile = "images.dart"
      // Class name for images
      className = "AppImages"
      // Image file format: svg, png, or webp
      format = "png"
      // [optional] An array of asset scales that should be downloaded. The valid values are 1, 2, 3. The default value is [1, 2, 3].
      scales = new Listing { 1.0; 2.0; 3.0 }
      // [optional] Format options for webp format only
      // webpOptions = new Common.WebpOptions {
      //   // Encoding type: lossy or lossless
      //   encoding = "lossy"
      //   // Encoding quality in percents. Only for lossy encoding.
      //   quality = 90
      // }
    }
  }
}

// [optional] Batch orchestration settings.
// Read ONLY from the FIRST config when running `exfig batch`.
// Per-target `batch:` blocks in subsequent configs are ignored (logged under -v).
// batch = new Batch.BatchConfig {
//   parallel = 3   // CLI --parallel overrides
//   failFast = false   // CLI --fail-fast overrides
//   resume = false   // CLI --resume overrides
// }
"""#
