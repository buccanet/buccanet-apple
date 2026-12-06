# Contributing to the Buccanet iPhone and Mac app

Thank you for helping. Bug reports, fixes and documentation improvements are welcome.

## Before you start

1. Open an issue before a large change, so the design can be discussed first.
2. A change to the protocol, the SDK or the encryption starts in the core repository (https://github.com/buccanet/buccanet), which this app builds on as a submodule in `vendor/buccanet`.
3. Report security issues privately, as described in https://github.com/buccanet/buccanet/blob/main/SECURITY.md.

## Build and test

Build and test steps are in [README.md](README.md). UI tests on the iPhone run in the simulator. A Mac UI test types real keys into the window in front, so run it only on a Mac nobody is using.

## License of contributions

The app is licensed under the GNU Affero General Public License 3.0 ([LICENSE](LICENSE)). By opening a pull request, you agree that your contribution is licensed under AGPL 3.0.

The copyright holder, Ilan Ohayon, publishes the app on the App Store and Google Play through EMMANUEL MANAGEMENT SAS, under the terms of those stores. A code contribution can only be merged once its author signs a contributor license agreement, which lets the copyright holder publish the contributed code in those stores. The maintainers send the agreement on the pull request. Issues, bug reports and design discussions need no signature.

## Code of conduct

Everyone taking part in this project follows the code of conduct at https://github.com/buccanet/buccanet/blob/main/CODE_OF_CONDUCT.md.
