#!/usr/bin/env bash
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

set -euo pipefail

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
go_root=$(mktemp -d)
trap 'rmdir "$go_root"' EXIT

find() {
	printf '%s\n' "$go_root"
}

go() {
	printf '%s\n' 'go version go1.25'
}

check_go_selection() (
	export LANG=C.UTF-8
	export DEFAULT_GO_VERSION=1.25
	# shellcheck source=/dev/null
	source "$repo_root/scripts/code-interpreter-env.sh" go "$@"
	if [[ "$LANG" != C.UTF-8 ]]; then
		echo "expected Go version selection to preserve LANG, got $LANG" >&2
		exit 1
	fi
	[[ "$GOROOT" == "$go_root" ]]
)

check_go_selection 1.25
check_go_selection
