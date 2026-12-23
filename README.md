[![CI](https://github.com/Adamant-im/adamant-iOS/actions/workflows/ci.yml/badge.svg?branch=develop)](https://github.com/Adamant-im/adamant-iOS/actions/workflows/ci.yml) [![GitHub release](https://img.shields.io/github/v/release/adamant-im/adamant-iOS?color=24bd13)](https://github.com/Adamant-im/adamant-iOS/releases) [![License](https://img.shields.io/github/license/adamant-im/adamant-iOS)](LICENSE)

# ADAMANT Messenger for iOS and macOS

ADAMANT Messenger is an open-source decentralized messenger and non-custodial wallet built on the ADAMANT blockchain.
This repository contains the native app for iPhone, iPad and Macs with Apple silicon.

[Download on the App Store](https://apps.apple.com/app/adamant-messenger/id1341473829)

> Your ADAMANT passphrase cannot be recovered by developers, support, or infrastructure operators. Store it offline and treat it like a wallet seed phrase.

<p>
  <img src=".github/images/chats.jpg" width="24%" alt="List of chats">
  <img src=".github/images/transfers.jpg" width="24%" alt="Transfers of coins in a chat">
  <img src=".github/images/files.jpg" width="24%" alt="Photos and files in a chat">
  <img src=".github/images/wallets.jpg" width="24%" alt="List of wallets">
</p>

## Highlights

- Anonymous accounts: no phone number, email or contact list
- End-to-end encrypted chats, stored in the blockchain
- Built-in wallets for ADM, BTC, ETH, DOGE, DASH, USDT, USDC and other ERC-20 tokens, with transfers right in chats
- Encrypted photos and files, stored in IPFS
- Replies, reactions, Markdown and push notifications
- Many independent nodes with automatic failover; you can add your own
- Private keys never leave the device
- Available in Arabic, Chinese, English, French, German, Japanese, Russian and Spanish

## Requirements

- iOS or iPadOS 16, or macOS 13 on Apple silicon
- Xcode 26 or newer to build the app

## Quick start

```bash
git clone https://github.com/Adamant-im/adamant-iOS.git
cd adamant-iOS
make setup
open Adamant.xcworkspace
```

Choose the `Adamant.Dev` scheme and run it in a simulator. See [CONTRIBUTING.md](CONTRIBUTING.md) for running on a device, tests and releases.

## Links

| Resource      | Link                                                                     |
| ------------- | ------------------------------------------------------------------------ |
| Website       | [adamant.im](https://adamant.im)                                         |
| Other apps    | [Web, Tor, Android and desktop](https://github.com/Adamant-im/adamant-im) |
| Documentation | [docs.adamant.im](https://docs.adamant.im)                               |
| Releases      | [GitHub Releases](https://github.com/Adamant-im/adamant-iOS/releases)    |

## Contributing

Issues and pull requests are welcome. Start with [CONTRIBUTING.md](CONTRIBUTING.md). AI agents follow [AGENTS.md](AGENTS.md).

## License

[GPL-3.0](LICENSE)
