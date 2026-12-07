#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p target/self-test-classes
mapfile -t SOURCES < <(find src/main/java src/test/java -name '*.java')
javac --release 17 -encoding UTF-8 -d target/self-test-classes "${SOURCES[@]}"
java -cp target/self-test-classes com.raye.server.protocol.JsonSelfTest
java -cp target/self-test-classes com.raye.server.repository.ProductRepositorySelfTest
java -cp target/self-test-classes com.raye.server.repository.OrderRepositorySelfTest
java -cp target/self-test-classes com.raye.server.repository.SubscriptionRepositorySelfTest
java -cp target/self-test-classes com.raye.server.repository.UserFileRepositorySelfTest
java -cp target/self-test-classes com.raye.server.service.AuthServiceSelfTest
