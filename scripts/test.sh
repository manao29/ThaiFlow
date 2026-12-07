#!/bin/zsh
set -eu
cd "${0:A:h}/.."
mkdir -p .build-direct
swiftc -swift-version 5 -parse-as-library -emit-module -emit-object -module-name ThaiFlowCore Sources/ThaiFlowCore/Session.swift -emit-module-path .build-direct/ThaiFlowCore.swiftmodule -o .build-direct/ThaiFlowCore.o
swiftc -swift-version 5 -I .build-direct scripts/test-core.swift .build-direct/ThaiFlowCore.o -o .build-direct/core-tests
.build-direct/core-tests
mkdir -p .build-direct/clipboard-tests
cp scripts/test-clipboard.swift .build-direct/clipboard-tests/main.swift
swiftc -swift-version 5 -I .build-direct Sources/ThaiFlow/Insertion.swift .build-direct/clipboard-tests/main.swift .build-direct/ThaiFlowCore.o -o .build-direct/clipboard-tests/run
.build-direct/clipboard-tests/run
mkdir -p .build-direct/hotkey-tests
cp scripts/test-hotkey.swift .build-direct/hotkey-tests/main.swift
swiftc -swift-version 5 -I .build-direct Sources/ThaiFlow/Hotkey.swift .build-direct/hotkey-tests/main.swift .build-direct/ThaiFlowCore.o -o .build-direct/hotkey-tests/run
.build-direct/hotkey-tests/run
mkdir -p .build-direct/formatter-tests
cp scripts/test-formatter.swift .build-direct/formatter-tests/main.swift
swiftc -swift-version 5 Sources/ThaiFlow/ThaiTextFormatter.swift .build-direct/formatter-tests/main.swift -o .build-direct/formatter-tests/run
.build-direct/formatter-tests/run
mkdir -p .build-direct/model-tests
cp scripts/test-model.swift .build-direct/model-tests/main.swift
swiftc -swift-version 5 -I .build-direct Sources/ThaiFlow/AppModel.swift Sources/ThaiFlow/ThaiTextFormatter.swift scripts/test-model-stubs.swift .build-direct/model-tests/main.swift .build-direct/ThaiFlowCore.o -o .build-direct/model-tests/run
.build-direct/model-tests/run
mkdir -p .build-direct/correction-tests
cp scripts/test-correction.swift .build-direct/correction-tests/main.swift
swiftc -swift-version 5 Sources/ThaiFlow/TextCorrection.swift .build-direct/correction-tests/main.swift -o .build-direct/correction-tests/run
.build-direct/correction-tests/run
mkdir -p .build-direct/keyboard-tests
cp scripts/test-keyboard.swift .build-direct/keyboard-tests/main.swift
swiftc -swift-version 5 Sources/ThaiFlow/ThaiKeyboard.swift Sources/ThaiFlow/ThaiPredictor.swift Sources/ThaiFlow/CandidateBar.swift .build-direct/keyboard-tests/main.swift -o .build-direct/keyboard-tests/run
.build-direct/keyboard-tests/run
