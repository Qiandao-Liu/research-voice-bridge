# Research Voice Bridge

- Keep README.md and README.zh-CN.md aligned when setup, commands, defaults, permissions or limitations change. Use the command names registered in package.json.
- Run `npm test` for each usable revision. Run `bash package.sh` on Apple Silicon for changes that affect the extension or its packaged documentation. Report any checks that still need hardware or manual verification.
- For work the repository owner has authorized for publication, commit and push each verified, usable revision to the agreed upstream branch. Check the diff first, exclude unrelated work, secrets and local build products, and verify the remote commit. Never force-push. Contributors working from forks should use their own branches and pull requests.
- For a new extension version, run `bash package.sh --refresh-launcher` and commit the refreshed Finder launcher and model-free VSIX template. Keep the full VSIX local.
