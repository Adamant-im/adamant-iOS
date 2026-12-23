# Module Deep Dive

Detailed breakdown of key modules and their responsibilities.

## Chat Module (`Adamant/Modules/Chat/`)

Handles all messaging functionality:

- Message composition and sending
- Message rendering and display
- Rich message types (text, transfers, reactions)
- File attachments and media
- Message encryption/decryption
- The list of chats is in `Adamant/Modules/ChatsList/`

**Key files:**

- `View/ChatViewController.swift` — Main chat UI, based on MessageKit
- `ViewModel/ChatViewModel.swift` — State of the chat and actions of the user
- `ViewModel/ChatMessageFactory.swift` — Converts transactions to models of messages
- `ViewModel/ChatFileService.swift` — Sends and downloads files
- `View/Subviews/` — Cells for different kinds of messages

## Wallets Module (`Adamant/Modules/Wallets/`)

Multi-blockchain wallet system:

- `WalletsService/` — Wallet service orchestration
- `Adamant/` — ADAMANT token wallet
- `Bitcoin/` — Bitcoin wallet
- `Ethereum/` — Ethereum and ERC20 tokens
- `Dash/`, `Doge/` — Bitcoin-family altcoins

**Each wallet module contains:**

- `*ApiService.swift` — Blockchain API with node failover
- `*WalletService.swift` — Wallet business logic
- `*WalletFactory.swift` — UI factory for wallet screens
- `*TransactionDetailsViewController.swift` — Transaction UI

## Account Module (`Adamant/Modules/Account/`)

User account management:

- Profile information
- Security settings
- QR code display
- Account export/backup

## Login Module (`Adamant/Modules/Login/`)

Authentication flows:

- Passphrase entry
- Biometric authentication
- Account creation
- Account import

## Settings Module (`Adamant/Modules/Settings/`)

App configuration:

- General settings
- Security options
- Node management
- Notification preferences

## TransactionsStatusService Module

Transaction status tracking:

- Multi-blockchain transaction monitoring
- Status updates and notifications
- Transaction confirmation tracking

## Data Providers (`Adamant/Services/DataProviders/`)

Core Data integration:

- `AdamantAccountsProvider.swift` — Account/contact management
- `AdamantTransfersProvider.swift` — Transaction history
- `AdamantChatsProvider.swift` — Chat messages
- `InMemoryCoreDataStack.swift` — Core Data stack, nothing is written to disk
- Background sync and updates

## API Services

Network layer:

- `Adamant/Services/ApiServiceCompose.swift` — API service composition
- `CommonKit/Sources/CommonKit/Services/ApiService/AdamantApiService.swift` — ADAMANT node communication
- `CommonKit/Sources/CommonKit/Services/HealthCheck/` — Health checks and choice of nodes
- Node health checks and automatic failover
- Request/response handling
