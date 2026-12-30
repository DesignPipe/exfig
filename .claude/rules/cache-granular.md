---
paths:
  - "Sources/ExFigCLI/Cache/**"
---

# Granular Node-Level Cache

This rule covers the experimental granular caching system for per-node change detection.

## Overview

When `--experimental-granular-cache` is used with `--cache`, the system tracks per-node content hashes to skip unchanged
assets even when the file version changes:

```bash
# Enable granular tracking
exfig icons --cache --experimental-granular-cache
exfig images --cache --experimental-granular-cache
exfig batch --cache --experimental-granular-cache

# Force full re-export (clears node hashes)
exfig icons --cache --experimental-granular-cache --force
exfig batch --cache --experimental-granular-cache --force
```

## How It Works

1. Compute FNV-1a 64-bit hash of each node's visual properties (fills, strokes, effects, rotation, children - recursive)
2. Compare hashes with cached values from previous export
3. Export only nodes whose hashes differ
4. Update cache with new hashes after successful export

## Hashed Properties

**Node properties:**
- `name`, `type`, `fills`, `strokes`, `strokeWeight`, `strokeAlign`, `strokeJoin`, `strokeCap`
- `effects`, `opacity`, `blendMode`, `clipsContent`, `rotation`, `children`

**Paint (fills/strokes):**
- `type`, `blendMode`, `color`, `opacity`, `gradientStops`

**Effect:**
- `type`, `radius`, `spread`, `offset`, `color`, `visible`

**Excluded properties:**
- `boundVariables`, `absoluteBoundingBox`, `absoluteRenderBounds`, `constraints`, `interactions`

## Key Files

- `Sources/ExFigCLI/Cache/GranularCacheManager.swift` - Per-node hash tracking
- `Sources/ExFigCLI/Cache/NodeHasher.swift` - FNV-1a hash computation with recursive children
- `Sources/ExFigCLI/Cache/FNV1aHasher.swift` - Pure Swift FNV-1a 64-bit implementation
- `Sources/FigmaAPI/Model/NodeHashableProperties.swift` - Hashable visual properties struct
- `Sources/FigmaAPI/Model/FloatNormalization.swift` - Float normalization for stable hashing
- `Sources/ExFigCLI/Cache/ExportCacheStore.swift` - Cache file: one record for each config and asset type
- `Sources/ExFigCLI/Batch/SharedGranularCache.swift` - Shared cache struct for batch mode
- `Sources/ExFigCLI/Batch/BatchContext.swift` - Unified TaskLocal storage for all batch data

## Batch Mode Behavior

When using granular cache in batch mode (`exfig batch --cache --experimental-granular-cache`), the cache is shared
across all parallel config workers to avoid race conditions:

1. Cache is loaded once before batch execution and shared via `@TaskLocal`
2. Workers read from shared cache (no disk I/O during parallel execution)
3. Workers do not write the cache file in batch mode
4. Workers return an `ExportRecord` for each asset type in `ExportStats.records`
5. `BatchSession` applies the records of a config and saves the file when that config is complete
6. Batch summary shows aggregated granular cache stats: `Granular cache: N nodes skipped, M nodes exported`

This pattern ensures:

- No race conditions: `BatchSession` is the only writer
- One record holds the version and the hashes, so they cannot disagree
- Each config has its own record, also when many configs read one Figma file
- A stopped batch keeps the results of the configs that it completed

## Cache File (schema 3)

`ExportCacheStore` keeps one record for each consumer: config + asset type.

```toon
rules[5]{rule,reason}:
  One record for each consumer,An export of icons says nothing about images or about a different config
  A record replaces the previous one,Old hashes can hide a change
  A filtered export writes no record,It exports only a part of the assets
  "`--force` forgets the record before the export",A forced export that fails must run again
  A v1 or v2 file gives an empty cache,It does not say who exported the file
```

The config key is the path relative to the directory of the cache file (`ExportConsumer.configKey`),
so two projects can share one cache file.

## Light/Dark Pairing (mandatory in single-file mode)

In `useSingleFile` + `suffixDarkMode` mode, filtering to changed nodes alone breaks
`ImagesProcessor.process(light:dark:)` — it requires matching pairs and throws
`AssetsValidatorError.countMismatch` (`Asset count mismatch: light=0, dark=1`) when only one side changed.

Every single-file granular path MUST use the pairing-aware variant so a changed dark node drags its
light sibling into the export:

```toon
paths[3]{caller,method,pairing}:
  IconsLoader.loadFromSingleFileWithGranularCache,loadVectorImagesWithGranularCacheAndPairing,required
  ImagesLoader.loadFromSingleFileWithGranularCache (PNG),loadPNGImagesWithGranularCache(darkModeSuffix:),required
  ImagesLoader.loadFromSingleFileWithGranularCache (SVG),loadVectorImagesWithGranularCacheAndPairing,required
```

`loadFromLightAndDarkFileWithGranularCache` must NOT pair (`darkModeSuffix: nil`) — light and dark live
in separate files and are filtered independently.

Pairing matches on `baseName(for: component.iconName, darkModeSuffix:)`, so `darkSuffix` must be the
same value later passed to `splitByDarkMode` (both default to `"_dark"` when `suffixDarkMode` is unset).

Regression tests: `IconsLoaderGranularCachePairingTests`, `ImagesLoaderGranularCachePairingTests`.

## Known Limitations

- Config changes (output path, format, scale) are not detected - use `--force` when config changes
- First run with granular cache populates hashes, subsequent runs benefit from tracking
- Uses ~25KB per 1000 nodes in cache file
- Output directory is not cleared - only changed files are overwritten, deleted assets remain on disk

## Graceful Degradation

`GranularCacheManager.filterChangedComponents()` catches node fetch errors (Access denied, rate limits)
and returns ALL components with empty hashes — export proceeds without filtering rather than failing.
This matches the pre-fetch fallback behavior in `Batch.preFetchNodesIfNeeded()`.

## Performance

| Scenario                        | Without Granular | With Granular | Savings |
| ------------------------------- | ---------------- | ------------- | ------- |
| 100 illustrations, 0 changed    | 60s full export  | <1s (skip)    | 98%     |
| 100 illustrations, 3 changed    | 60s full export  | ~3s selective | 95%     |
| 500 icons, 5 changed            | 45s full export  | ~5s selective | 89%     |
| All assets changed (worst case) | 45s full export  | 45s + ~55ms   | ~0%     |
