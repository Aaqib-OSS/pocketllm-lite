# Use the models on your computer

If your computer runs Ollama, LM Studio or another model server, Blorple can
chat with its models over your own network. The larger model runs on the
computer, the chat stays on the phone, and nothing goes through a server of
ours. When the computer is off, a model on the phone can answer instead.

Open **Settings › Providers › Computers**.

## Two ways to connect

| | With a code | Without a code |
|---|---|---|
| Needs | `blorple share-models` on the computer | A model server open to your network |
| Connection | Encrypted | Not encrypted |
| Who can use the models | Phones with the code | Everyone on the network, unless the server asks for a key |
| Model server | Can stay closed to the network | Must listen on the network |

### With a code

On the computer, start your model server, then run:

```
blorple share-models
```

It looks for Ollama, LM Studio, llama.cpp, vLLM and Jan on that computer, opens
one encrypted port (8766) with its own key, and shows a QR code. In Blorple tap
**Scan a code** and take a photo of it. The photo is read on the phone and then
deleted. You can also copy the link under the code and use **Paste a link**.

Keep the program running while you chat. Ctrl-C stops sharing.

| Option | Use it when |
|---|---|
| `--url ADDRESS` | Your model server uses another port |
| `--host ADDRESS` | The computer has several networks and the code shows the wrong one |
| `--port N` | Port 8766 is taken |
| `--name NAME` | You want another name in Blorple |
| `--new-key` | A phone was lost. Every phone has to pair again |

### Getting the program

`blorple` is the bridge that Code mode uses. On Linux the setup script installs
it. For Windows and macOS, download the file for your computer from the
[latest release](https://github.com/blorpleapp/blorple/releases/latest) and check
it against `SHA256SUMS.bridge`:

| Computer | File |
|---|---|
| Windows | `blorple-bridge-windows-amd64.exe` |
| Mac with an Apple chip | `blorple-bridge-darwin-arm64` |
| Mac with an Intel chip | `blorple-bridge-darwin-amd64` |

Rename it to `blorple` (`blorple.exe` on Windows) and run it in a terminal from
its folder. On a Mac, first run `chmod +x blorple`. The files are not signed by
Microsoft or Apple, so Windows or macOS may warn you the first time. You can also
build it yourself with [Go](https://go.dev/dl/):

```
cd bridge
go build -o blorple .
```

On a Mac it only shares models; Code mode
needs Linux, Termux or Windows. The first time, Windows asks whether the program
may use the network: allow it for private networks.

### Without a code

Let the model server listen on the network first:

- Ollama: set `OLLAMA_HOST=0.0.0.0` and restart it.
- LM Studio: Developer › Server settings › Serve on local network.
- llama.cpp: start `llama-server` with `--host 0.0.0.0`.

Then tap **Find on this network**. Blorple tries six well-known ports on the
other addresses of your Wi-Fi network. It connects without a key and sends
nothing about you. The search runs only when you tap it.

Messages on this kind of connection can be read by others on the network. Use it
at home, not in a café.

## When the computer does not answer

Tap a paired computer and choose what happens under **If it does not answer**:

- **A model on this phone.** It answers this one message, and a note under the
  reply says so. The next message goes to the computer again.
- **Show a message.** You see that the computer did not answer. Words that had
  already arrived stay in the chat.

A model server can be silent for minutes while it loads a large model. Blorple
does not give up on it then: after 20 seconds of silence it asks the computer
whether it is still there, and only stops when that fails too.

A message with a picture only goes to a phone model that can see pictures.

## What is trusted with what

- **The code is a key.** Anyone with a photo of it can use the models until you
  run `--new-key`. They cannot reach files or other programs on the computer.
- **The certificate is checked before anything is sent.** The code holds its
  fingerprint. If another computer takes over the address, it gets neither the
  key nor a message, and Blorple asks you to pair again.
- **A link cannot pair by itself.** Any web page can contain a `blorple://`
  link. Opening one only shows the computer, its address and a **Pair** button,
  and it can only point to an address on your network.
- **Keys are stored encrypted on the phone.**
- **Strict Offline blocks computers too.** They are another device, even when
  they stand next to you. If you chose a model for "If it does not answer",
  that one writes the reply on the phone.
- Connections are listed in the Network audit log as "Paired computer"
  and "Looking for computers".

## Problems

| You see | Try |
|---|---|
| No model server found | Phone and computer have to be on the same network. Guest networks often keep devices apart |
| Not reachable | Is the computer awake, the program running, and port 8766 allowed in its firewall? |
| Pair again | The key or certificate changed. Scan a new code |
| The computer got a new address | Tap **Find on this network** once. A computer paired with a code is recognised and updated |
| No QR code in this photo | Fill about half of the picture with the code, and avoid glare |

## Limits

- Same network only. To reach the computer from elsewhere, use a VPN such as
  Tailscale and enter its address with `--host`.
- Blorple cannot tell from a model list whether a model sees pictures or uses
  tools. Turn these on in the computer's settings.
