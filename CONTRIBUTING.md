# Contributing

Bug reports, fixes and docs improvements are all welcome. For anything bigger, open an issue first so you don't spend an evening on something I can't merge.

To build and test locally you need Docker, curl and jq:

```sh
ver=0.9.0
sum=$(curl -fsSL https://proton.me/download/drive/cli/version.json |
  jq -r --arg v "$ver" '.Releases[] | select(.Version == $v) | .Files[] | select(.Platform == "linux/x64") | .Sha512CheckSum')

docker build -t protondrive-test \
  --build-arg CLI_VER="$ver" --build-arg CLI_ARCH=x64 --build-arg CLI_SHA512="$sum" .
scripts/smoke-test.sh protondrive-test linux/amd64 "$ver"
```

On an ARM machine use `linux/arm64`, `arm64` and `linux/arm64`.

Pull requests run hadolint, shellcheck and the same smoke test. If it's your first one here, I have to click a button before the checks start, so don't worry if nothing happens right away.

Please don't paste login links or anything from your state volume into issues.
