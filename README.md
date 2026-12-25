# yaml

Use this package when you read YAML text, or write a YAML 1.2 emitter and need the information models of the specification at yaml.org to target: the event stream of YAML.Serialization.Stream and the node graph of YAML.Representation.Graph.

Class: standard.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €1,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/yaml", branch: "main")`
- `.product(name: "YAML", package: "yaml")`
- `.product(name: "YAML Standard Library Integration", package: "yaml")`

Module `Either` here has the same name as the one of pointfreeco/swift-prelude; to use both, write:

`.product(name: "Either", package: "swift-prelude", moduleAliases: ["Either": "PointFreeEither"])`

Module `Lazy` here has the same name as the one of guillermomuntaner/Burritos; to use both, write:

`.product(name: "Burritos", package: "Burritos", moduleAliases: ["Lazy": "BurritosLazy"])`

Module `Storage` here has the same name as the one of supabase/supabase-swift; to use both, write:

`.product(name: "Storage", package: "supabase-swift", moduleAliases: ["Storage": "SupabaseStorage"])`

Module `Tagged` here has the same name as the one of pointfreeco/swift-tagged; to use both, write:

`.product(name: "Tagged", package: "swift-tagged", moduleAliases: ["Tagged": "PointFreeTagged"])`

## Products

- `YAML` (library)
- `YAML Standard Library Integration` (library)

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Interface

### YAML

- `YAML` (enum)
- `YAML.Compose` (enum)
- `YAML.Compose.Error` (enum)
- `YAML.Compose.Schema` (struct)
- `YAML.Limits` (struct)
- `YAML.Parse` (enum)
- `YAML.Parse.Comment` (enum)
- `YAML.Parse.Continuation` (enum)
- `YAML.Parse.Documents` (struct)
- `YAML.Parse.Error` (enum)
- `YAML.Parse.Name` (enum)
- `YAML.Parse.Options` (struct)
- `YAML.Parse.Verbatim` (enum)
- `YAML.Present` (enum)
- `YAML.Present.Break` (enum)
- `YAML.Present.Error` (enum)
- `YAML.Present.Marker` (enum)
- `YAML.Present.Options` (struct)
- `YAML.Presentation` (enum)
- `YAML.Presentation.Directive` (enum)
- `YAML.Presentation.Style` (enum)
- `YAML.Representation` (enum)
- `YAML.Representation.Graph` (struct)
- `YAML.Representation.Graph.Builder` (struct)
- `YAML.Representation.Graph.Error` (enum)
- `YAML.Representation.Mapping` (enum)
- `YAML.Representation.Mapping.Entry` (struct)
- `YAML.Representation.Node` (struct)
- `YAML.Representation.Node.Identifier` (typealias)
- `YAML.Representation.Node.Kind` (enum)
- `YAML.Schema` (enum)
- `YAML.Schema.Identifier` (enum)
- `YAML.Serialization` (enum)
- `YAML.Serialization.Anchor` (struct)
- `YAML.Serialization.Event` (enum)
- `YAML.Serialization.Stream` (struct)
- `YAML.Serialize` (enum)
- `YAML.Serialize.Collection` (enum)
- `YAML.Serialize.Error` (enum)
- `YAML.Serialize.Options` (struct)
- `YAML.Serialize.Order` (enum)
- `YAML.Source` (enum)
- `YAML.Tag` (enum)
- `YAML.Version` (struct)

### YAML_Standard_Library_Integration

- `YAML.Dump` (struct)
- `YAML.Source.Location` (struct)

## Notice

The cases in `Tests/YAML Tests/Suite.Cases.swift` are those of [yaml-test-suite](https://github.com/yaml/yaml-test-suite), Copyright (c) 2016-2020 Ingy döt Net, under the MIT licence in `Tests/LICENSE-MIT`.
