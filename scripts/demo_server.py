#!/usr/bin/env python3
"""Fake nodes for UI tests and App Store screenshots.

Answers as ADM, coin, IPFS and rate nodes, so a debug build works without real accounts:

    scripts/demo_server.py [port]
    launch arguments of the app: -demoServer http://127.0.0.1:8080/<locale>

Locales are the keys of demo_chats.json. All people, messages, balances and transactions are made up.
Requires PyNaCl and Pillow.
"""

import functools
import hashlib
import io
import json
import math
import pathlib
import random
import re
import socketserver
import struct
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, unquote, urlsplit

import nacl.bindings as sodium
from PIL import Image, ImageDraw, ImageFilter

# The account exists only in this script. Never send anything to it
PASSPHRASE = "crystal garden museum lawn velvet solar pencil harvest orbit tunnel canvas game"
ADAMANT_EPOCH = 1504371600
TEXTS = json.loads((pathlib.Path(__file__).parent / "demo_chats.json").read_text(encoding="utf-8"))

BALANCES = {"ADM": 1240.5, "BTC": 0.04217, "ETH": 1.2084, "DOGE": 5320, "DASH": 3.75}
TOKENS = {
    "0xdac17f958d2ee523a2206206994597c13d831ec7": 1250_500000,  # USDT
    "0xa0b86991c6218b36c1d19d4a2e9eb0ce3606eb48": 480_250000,  # USDC
}
RATES = {
    "USD": {"ADM": 0.0125, "BTC": 98250, "ETH": 3940, "DOGE": 0.32, "DASH": 41.8, "USDT": 1, "USDC": 1},
    "EUR": 0.92, "RUB": 88.0, "CNY": 7.2, "JPY": 151.0,
}


class Keys:
    def __init__(self, seed):
        self.public, self.private = sodium.crypto_sign_seed_keypair(seed)
        digest = hashlib.sha256(self.public).digest()
        self.address = f"U{int.from_bytes(digest[:8], 'little')}"

    @classmethod
    def from_passphrase(cls, passphrase):
        seed = hashlib.pbkdf2_hmac("sha512", passphrase.encode(), b"mnemonic", 2048)
        return cls(hashlib.sha256(seed).digest())

    def encrypt(self, data, recipient):
        """Returns encrypted data and a nonce, the way the app does it"""
        nonce = hashlib.sha256(data + recipient.public).digest()[:24]
        encrypted = sodium.crypto_box(
            data,
            nonce,
            sodium.crypto_sign_ed25519_pk_to_curve25519(recipient.public),
            sodium.crypto_sign_ed25519_sk_to_curve25519(self.private),
        )
        return encrypted, nonce.hex()

    def encrypt_value(self, value):
        """Encrypts a value that only the owner can read, such as the address book"""
        key = bytearray(hashlib.sha512(hashlib.sha256(self.private).digest()).digest()[:32])
        key[0] &= 248
        key[31] = key[31] & 127 | 64
        data = json.dumps({"payload": value}).encode()
        nonce = hashlib.sha256(data).digest()[:24]
        return json.dumps({"message": sodium.crypto_secretbox(data, nonce, bytes(key)).hex(), "nonce": nonce.hex()})

    def sign_state(self, timestamp, key, value):
        """The app checks that a saved value is signed by its owner"""
        data = struct.pack("<BI", 9, timestamp) + self.public + bytes(8 + 8) + (value + key).encode() + struct.pack("<I", 0)
        return sodium.crypto_sign(hashlib.sha256(data).digest(), self.private)[:64].hex()


OWNER = Keys.from_passphrase(PASSPHRASE)
CONTACTS = [Keys(hashlib.sha256(f"demo contact {index}".encode()).digest()) for index in range(8)]


def landscape(seed, sky, mountains, sun):
    """Draws a picture for chats, so that no photos are needed"""
    width, height = 1200, 900
    rng = random.Random(seed)
    top, bottom = sky
    column = Image.new("RGB", (1, height))
    for y in range(height):
        ratio = min(1, y / (height * 0.7))
        column.putpixel((0, y), tuple(round(a + (b - a) * ratio) for a, b in zip(top, bottom)))
    image = column.resize((width, height))

    x, y, radius, color = sun
    glow = Image.new("L", (width, height), 0)
    ImageDraw.Draw(glow).ellipse([x - radius * 3, y - radius * 3, x + radius * 3, y + radius * 3], fill=120)
    image.paste(color, mask=glow.filter(ImageFilter.GaussianBlur(radius)))
    disc = Image.new("L", (width, height), 0)
    ImageDraw.Draw(disc).ellipse([x - radius, y - radius, x + radius, y + radius], fill=255)
    image.paste(color, mask=disc.filter(ImageFilter.GaussianBlur(2)))

    far, near = mountains
    layers = 5
    for layer in range(layers):
        ratio = layer / (layers - 1)
        base = height * (0.5 + 0.38 * ratio)
        waves = [(rng.uniform(0.5, 3) * 2**i, rng.uniform(0, 6.3), 95 / 1.9**i) for i in range(7)]
        points = [
            (px, base + sum(size * abs(math.sin(px / width * f + phase)) - size / 2 for f, phase, size in waves))
            for px in range(0, width + 1, 4)
        ]
        color = tuple(round(a + (b - a) * ratio) for a, b in zip(far, near))
        ImageDraw.Draw(image).polygon([(0, height), *points, (width, height)], fill=color)
    return image


PICTURES = [
    lambda: landscape(4, ((58, 74, 128), (255, 176, 120)), ((190, 124, 128), (38, 28, 54)), (820, 430, 46, (255, 236, 190))),
    lambda: landscape(11, ((84, 150, 214), (214, 234, 244)), ((146, 180, 204), (24, 62, 72)), (300, 200, 40, (255, 252, 232))),
    lambda: landscape(23, ((24, 28, 66), (122, 92, 150)), ((84, 74, 128), (12, 14, 32)), (880, 210, 34, (240, 240, 255))),
    lambda: landscape(37, ((250, 178, 116), (255, 224, 170)), ((214, 142, 98), (74, 38, 34)), (420, 380, 52, (255, 248, 214))),
]


@functools.lru_cache
def picture(index, width):
    image = PICTURES[index]()
    buffer = io.BytesIO()
    image.resize((width, width * image.height // image.width), Image.LANCZOS).save(buffer, "JPEG", quality=88)
    return buffer.getvalue()


class World:
    """Chats, files and wallet addresses of one locale"""

    def __init__(self, locale):
        self.locale = locale
        self.texts = TEXTS.get(locale, TEXTS["en-US"])
        self.files = {}
        self.states = {}
        self.payments = {}
        self.chats = {contact.address: [] for contact in CONTACTS}
        self.now = time.time()
        self.next_id = 7_000_000_000_000_000_000 + int(hashlib.sha256(locale.encode()).hexdigest()[:8], 16)

        for contact, name in zip(CONTACTS, self.texts["names"]):
            for coin in ("btc", "doge", "eth", "dash"):
                self.states[contact.address, f"{coin}:address"] = f"{coin}{contact.address}"
        book = {contact.address: {"displayName": name} for contact, name in zip(CONTACTS, self.texts["names"])}
        self.states[OWNER.address, "contact_list"] = OWNER.encrypt_value(book)
        if locale == "hostile":
            self.fill_with_hostile_messages()
        else:
            self.fill()

    def fill(self):
        texts = self.texts
        payer, traveler, *others = CONTACTS

        self.say(payer, OWNER, 26, texts["dinner"])
        self.say(payer, OWNER, 25, texts["owe"])
        self.say(OWNER, payer, 21, texts["treat"])
        self.pay(payer, OWNER, 14, "btc", "0.00021", texts["btc_comment"])
        self.say(OWNER, payer, 9, texts["fast"])
        self.say(OWNER, payer, 7, texts["adm_comment"], amount=150)
        self.say(payer, OWNER, 3, texts["gotit"])

        pictures = [self.attach_picture(traveler, OWNER, index) for index in range(len(PICTURES))]
        self.send_files(traveler, OWNER, 64, pictures, texts["summit"])
        self.say(OWNER, traveler, 58, texts["stunning"])
        self.send_files(traveler, OWNER, 52, [self.attach_document(traveler, OWNER, texts["route_file"])], texts["route"])
        self.say(OWNER, traveler, 47, texts["thanks_may"])

        emma, leo, daniel, nina, grandpa, alice = others
        self.say(OWNER, emma, 130, texts["friday"])
        self.say(leo, OWNER, 195, texts["ipfs_ok"])
        self.say(daniel, OWNER, 60 * 26, texts["backup"])
        self.pay(OWNER, nina, 60 * 28, "doge", "420", "")
        self.say(grandpa, OWNER, 60 * 50, texts["photo"])
        self.say(OWNER, alice, 60 * 75, texts["address"])

    def fill_with_hostile_messages(self):
        """Anyone can send any data, and the app must not crash. There was a real attack with a script in 2026"""
        scripts, markup, long_texts, files, contents, payments, *_ = CONTACTS

        script = '<script>items.push([String(item.name),item.value instanceof Uint8Array?Array.from(item.value):null])</script>'
        self.say(scripts, OWNER, 1, script)
        self.say(scripts, OWNER, 2, f'<img src=x onerror="{script}">' * 10)

        for minutes, text in enumerate((
            "[a)", "[a](", "[a]()", "[](a)", "[[[[a)", "![a)", "**", "***a**", "```", "`", "~~", "# ", "> ", "- ", "\\",
            "[a](httpx://example.com)", "[a](adm:)", "[a](javascript:alert(1))", "https://", "adm:U", "\u202egnp.exe", "\u0000", " ",
        ), start=3):
            self.say(markup, OWNER, minutes, text)

        self.say(long_texts, OWNER, 30, "long text " * 2000)
        self.say(long_texts, OWNER, 31, "W" * 20_000)
        self.say(long_texts, OWNER, 32, "a" + "\u0301" * 5000)
        self.say(long_texts, OWNER, 33, "[" * 5000 + "a)" * 5000)

        file = {**self.upload(b"not a picture", files, OWNER), "extension": "jpg", "mimeType": "image/jpeg", "size": 13}
        wrong_files = (
            {"resolution": [0, 0]},
            {"resolution": [1e308, 1e-308]},
            {"resolution": [-1, 5]},
            {"resolution": []},
            {"extension": "mp4", "mimeType": "video/mp4", "duration": 1e300, "size": 2**63 - 1},
            {"extension": "mp4", "mimeType": "video/mp4", "duration": -1e300, "size": -(2**63)},
            {"name": "../../Library/Preferences/settings", "extension": "plist"},
            {"name": "", "extension": "/../../x"},
            {"id": "../../api/node/status", "preview": {"id": "../x", "nonce": "wrong", "extension": "../y"}},
            {"id": 5, "nonce": [], "name": {}, "extension": 1, "size": "big", "resolution": "wide", "duration": None},
        )
        for minutes, values in enumerate(wrong_files, start=40):
            self.send_files(files, OWNER, minutes, [{**file, **values}], "")
        self.send_files(files, OWNER, 50, [{**file, **values} for values in wrong_files], "[a)")
        self.send_files(files, OWNER, 51, [], "")

        for minutes, content in enumerate((
            {},
            [],
            {"type": "eth_transaction"},
            {"type": "eth_transaction", "amount": "9" * 400, "hash": "", "comments": "[a)"},
            {"type": "eth_transaction", "amount": -1, "hash": 5, "comments": {}},
            {"type": "unknown_transaction", "amount": "1", "hash": "00"},
            {"reply_message": "[a)", "replyto_id": "-1"},
            {"reply_message": {"files": [{}], "storage": {}}, "replyto_id": "99999999999999999999999"},
            {"react_message": "a" * 5000, "reactto_id": "1"},
            {"files": {}, "storage": []},
        ), start=60):
            self.add(contents, OWNER, minutes, json.dumps(content), 2)
        self.add(contents, OWNER, 80, "{", 2)
        self.add(contents, OWNER, 81, "[" * 100_000, 2)

        self.say(payments, OWNER, 90, "[a)", amount=1)
        self.say(payments, OWNER, 91, script, amount=9_000_000_000)
        for chat in self.chats.values():
            chat.sort(key=lambda transaction: -transaction["timestamp"])

    def add(self, sender, recipient, minutes, content, chat_type, amount=0):
        encrypted, nonce = sender.encrypt(content.encode(), recipient)
        self.next_id += 1
        date = self.now - minutes * 60
        transaction = {
            "id": str(self.next_id),
            "height": 55_000_000 - int(minutes * 12),
            "blockId": str(self.next_id + 1000),
            "type": 8,
            "timestamp": int(date) - ADAMANT_EPOCH,
            "timestampMs": int((date - ADAMANT_EPOCH) * 1000),
            "senderPublicKey": sender.public.hex(),
            "recipientPublicKey": recipient.public.hex(),
            "senderId": sender.address,
            "recipientId": recipient.address,
            "amount": int(amount * 10**8),
            "fee": 100000,
            "signature": "00" * 64,
            "signatures": [],
            "confirmations": 5 + int(minutes * 12),
            "asset": {"chat": {"message": encrypted.hex(), "own_message": nonce, "type": chat_type}},
        }
        partner = recipient if sender is OWNER else sender
        self.chats[partner.address].insert(0, transaction)

    def say(self, sender, recipient, minutes, text, amount=0):
        self.add(sender, recipient, minutes, text, 1, amount)

    def pay(self, sender, recipient, minutes, coin, amount, comment):
        transaction_id = hashlib.sha256(f"{self.locale}{coin}{amount}{minutes}".encode()).hexdigest()
        self.payments[transaction_id] = (coin, sender, recipient, float(amount), int(self.now - minutes * 60))
        content = {"type": f"{coin}_transaction", "amount": amount, "hash": transaction_id, "comments": comment}
        self.add(sender, recipient, minutes, json.dumps(content), 2)

    def send_files(self, sender, recipient, minutes, files, comment):
        content = {"files": files, "storage": {"id": "ipfs"}, "comment": comment}
        self.add(sender, recipient, minutes, json.dumps(content), 2)

    def upload(self, data, sender, recipient):
        encrypted, nonce = sender.encrypt(data, recipient)
        file_id = "bafk" + hashlib.sha256(encrypted).hexdigest()[:55]
        self.files[file_id] = encrypted
        return {"id": file_id, "nonce": nonce}

    def attach_picture(self, sender, recipient, index):
        data = picture(index, 1200)
        return {
            **self.upload(data, sender, recipient),
            "name": f"IMG_{2041 + index}",
            "extension": "jpg",
            "mimeType": "image/jpeg",
            "size": len(data),
            "resolution": [1200, 900],
            "preview": {**self.upload(picture(index, 700), sender, recipient), "extension": "jpg"},
        }

    def attach_document(self, sender, recipient, name):
        data = b"%PDF-1.4\n" + name.encode() * 9000
        stem, extension = name.rsplit(".", 1)
        return {
            **self.upload(data, sender, recipient),
            "name": stem,
            "extension": extension,
            "mimeType": "application/pdf",
            "size": len(data),
        }

    def receive(self, transaction):
        """Saves a message that is sent by the app"""
        self.next_id += 1
        self.chats[transaction["recipientId"]].insert(0, {
            **transaction,
            "id": str(self.next_id),
            "blockId": str(self.next_id + 1000),
            "height": 55_000_001,
            "confirmations": 1,
            "fee": 100000,
        })
        return str(self.next_id)

    def coin_address(self, coin, keys):
        """The app saves addresses of the owner after logging in"""
        for _ in range(100):
            if address := self.states.get((keys.address, f"{coin}:address")):
                return address
            time.sleep(0.1)
        return None


world = functools.lru_cache(maxsize=None)(World)
world_lock = threading.Lock()


def adm_response(**values):
    return {"success": True, "nodeTimestamp": int(time.time()) - ADAMANT_EPOCH, **values}


def account(keys):
    balance = str(int(BALANCES["ADM"] * 10**8)) if keys is OWNER else "0"
    return {
        "address": keys.address,
        "publicKey": keys.public.hex(),
        "balance": balance,
        "unconfirmedBalance": balance,
        "unconfirmedSignature": 0,
        "secondSignature": 0,
        "secondPublicKey": None,
        "multisignatures": [],
        "u_multisignatures": [],
    }


def adm_api(world, path, query, body):
    everyone = [OWNER, *CONTACTS]

    if path == "/api/node/status":
        return adm_response(
            network={"height": 55_000_000 + int(time.time() - world.now) // 5},
            version={"build": "", "commit": "", "version": "0.11.3"},
            wsClient={"enabled": False, "port": 0},
        )
    if path in ("/api/accounts", "/api/accounts/getPublicKey"):
        found = next((k for k in everyone if query.get("address") == k.address or query.get("publicKey") == k.public.hex()), None)
        if not found:
            return {**adm_response(), "success": False, "error": "Account not found"}
        return adm_response(account=account(found), publicKey=found.public.hex())
    if path == "/api/states/get":
        value = world.states.get((query.get("senderId"), query.get("key")))
        sender = next((k for k in everyone if k.address == query.get("senderId")), OWNER)
        timestamp = int(world.now) - ADAMANT_EPOCH - 86400
        transactions = [] if value is None else [{
            "id": "6000000000000000001",
            "height": 50_000_000,
            "blockId": "1",
            "type": 9,
            "timestamp": timestamp,
            "senderPublicKey": sender.public.hex(),
            "senderId": sender.address,
            "recipientId": None,
            "amount": 0,
            "fee": 100000,
            "signature": sender.sign_state(timestamp, query["key"], value),
            "confirmations": 1000,
            "asset": {"state": {"key": query["key"], "value": value, "type": 0}},
        }]
        return adm_response(count=str(len(transactions)), transactions=transactions)
    if path == "/api/states/store":
        transaction = body["transaction"]
        state = transaction["asset"]["state"]
        world.states[transaction["senderId"], state["key"]] = state["value"]
        return adm_response(transactionId="6000000000000000002")
    if match := re.fullmatch(r"/api/chatrooms/(U\d+)(?:/(U\d+))?", path):
        offset, limit = int(query.get("offset", 0)), int(query.get("limit", 25))
        if match[1] != OWNER.address:
            return adm_response(count="0", chats=[], messages=[])
        if match[2]:
            messages = world.chats.get(match[2], [])
            return adm_response(count=str(len(messages)), messages=messages[offset:offset + limit], participants=[])
        rooms = sorted(filter(None, world.chats.values()), key=lambda chat: -chat[0]["timestamp"])
        chats = [{"lastTransaction": chat[0], "participants": []} for chat in rooms]
        # A broken node promises more chats than it has
        count = len(chats) + (5 if world.locale == "hostile" else 0)
        return adm_response(count=str(count), chats=chats[offset:offset + limit])
    if path == "/api/chats/process":
        return adm_response(transactionId=world.receive(body["transaction"]))
    if path in ("/api/chats/get", "/api/transactions"):
        return adm_response(count="0", transactions=[])
    return None


def coin_api(world, path):
    if path == "/api/status":
        return {"info": {"version": 1140900, "protocolversion": 70015, "blocks": 5_600_000}}
    if path == "/blocks/tip/height":
        return 880_000
    if path == "/fee-estimates":
        return {"2": 4.1}
    if re.fullmatch(r"/api/addr/\w+/balance", path):
        return int(BALANCES["DOGE"] * 10**8)
    if match := re.fullmatch(r"/address/(\w+)", path):
        return {"address": match[1], "chain_stats": {"funded_txo_sum": int(BALANCES["BTC"] * 10**8), "spent_txo_sum": 0}}
    if match := re.fullmatch(r"(?:/api)?/tx/(\w+)", path):
        payment = world.payments.get(match[1])
        if not payment:
            return None
        coin, sender, recipient, amount, date = payment
        source, target = world.coin_address(coin, sender), world.coin_address(coin, recipient)
        satoshi = round(amount * 10**8)
        if coin == "btc":
            return {
                "txid": match[1],
                "vin": [{"txid": "11" * 32, "prevout": {"scriptpubkey_address": source, "value": satoshi + 900}}],
                "vout": [{"scriptpubkey_address": target, "value": satoshi}],
                "fee": 900,
                "status": {"confirmed": True, "block_height": 879_998, "block_hash": "22" * 32, "block_time": date},
            }
        return {
            "txid": match[1],
            "time": date,
            "valueIn": amount + 1,
            "valueOut": amount,
            "fees": 1,
            "confirmations": 1200,
            "blockhash": "33" * 32,
            "vin": [{"txid": "44" * 32, "vout": 0, "addr": source, "valueSat": satoshi + 10**8}],
            "vout": [{"value": str(amount), "scriptPubKey": {"addresses": [target]}}],
        }
    return None


def rpc(request):
    method, params = request.get("method"), request.get("params") or []
    quantity = lambda value: hex(int(value))  # noqa: E731
    results = {
        "getblockchaininfo": {"chain": "main", "blocks": 2_390_000},
        "getnetworkinfo": {"version": 290100, "buildversion": "22.1.3", "protocolversion": 70238},
        "getaddressbalance": {"balance": int(BALANCES["DASH"] * 10**8), "received": 0},
        "getaddresstxids": [],
        "eth_blockNumber": quantity(24_100_000),
        "web3_clientVersion": "Geth/v1.16.7-stable/linux-amd64/go1.25.3",
        "eth_chainId": "0x1",
        "net_version": "1",
        "eth_gasPrice": quantity(9 * 10**8),
        "eth_estimateGas": quantity(21_000),
        "eth_getTransactionCount": "0x3",
        "eth_getBalance": quantity(BALANCES["ETH"] * 10**18),
    }
    result = results.get(method)
    if method == "eth_call":
        balance = TOKENS.get(params[0]["to"].lower(), 0) if params[0].get("data", params[0].get("input", "")).startswith("0x70a08231") else 0
        result = "0x" + balance.to_bytes(32, "big").hex()
    return {"jsonrpc": "2.0", "id": request.get("id"), "result": result, "error": None}


def rates():
    usd = RATES["USD"]
    result = {f"{coin}/USD": value for coin, value in usd.items()}
    for currency, rate in RATES.items():
        if currency != "USD":
            result |= {f"{coin}/{currency}": value * rate for coin, value in usd.items()}
    return result


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def do_GET(self):
        self.respond(None)

    def do_POST(self):
        data = self.rfile.read(int(self.headers.get("Content-Length") or 0))
        self.respond(json.loads(data) if data else {})

    def respond(self, body):
        url = urlsplit(self.path)
        _, locale, host, *rest = unquote(url.path).split("/")
        path = "/" + "/".join(part for part in rest if part)
        query = {key: values[0] for key, values in parse_qs(url.query).items()}
        with world_lock:
            current = world(locale)

        if (file_id := path.rsplit("/", 1)[-1]) in current.files:
            return self.send(200, current.files[file_id], "application/octet-stream")

        now = int(time.time() * 1000)
        if isinstance(body, list):
            answer = [rpc(request) for request in body]
        elif body is not None and "method" in body:
            answer = rpc(body)
        elif host.startswith("info"):
            answer = {"success": True, "date": now, "result": rates()}
            if path == "/status":
                answer = {"success": True, "date": now, "ready": True, "updating": False, "next_update": now + 60000, "last_updated": now, "version": "1.2.0"}
            elif path == "/getHistory":
                answer["result"] = []
        elif path == "/api/node/info":
            answer = {"timestamp": now, "version": "1.2.0"}
        else:
            answer = adm_api(current, path, query, body)
            answer = coin_api(current, path) if answer is None else answer

        if answer is None:
            print("Unknown request:", host, path, url.query, body, flush=True)
            return self.send(404, b"{}", "application/json")
        self.send(200, json.dumps(answer).encode(), "application/json")

    def send(self, code, data, content_type):
        self.send_response(code)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, *_):
        pass


class Server(ThreadingHTTPServer):
    def server_bind(self):
        # HTTPServer looks for the domain name of the address here, it can take half a minute
        socketserver.TCPServer.server_bind(self)
        self.server_name, self.server_port = self.server_address[:2]


if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8080
    # The app sends many requests at once when it starts, they should not wait for the pictures
    for locale in TEXTS:
        world(locale)
    server = Server(("127.0.0.1", port), Handler)
    print(f"Listening on http://127.0.0.1:{port}, address {OWNER.address}", flush=True)
    server.serve_forever()
