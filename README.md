# geonav-teclado-mac

[Português](#português) | [English](#english)

## Português

Programa pequeno para o macOS que resolve dois problemas de teclados Bluetooth baratos, descobertos com o teclado Geonav OFTCW02SG (chip YiChip).

### Problema 1: o teclado cai toda vez que acorda

Depois de uns 10 minutos parado, o teclado dorme. Quando acorda, ele religa com a chave de pareamento guardada, mas recusa uma leitura que o Mac faz logo em seguida (o nome do fabricante, no serviço Device Information). Por causa dessa recusa, o macOS abre a janela **"Pedido de Conexão de: (nome do teclado)"**.

- Se a resposta for **Conectar** (o botão padrão, que o Enter aciona), o Mac tenta parear de novo, o teclado não responde e a conexão cai 30 segundos depois (no registro do macOS: `SMP timeout`, erro 4807). O único jeito de voltar é esquecer o teclado e parear do zero.
- Se a resposta for **Cancelar**, o Mac mantém a conexão que já estava criptografada e o teclado funciona normalmente.

**Só com isso já dá para resolver à mão: quando a janela aparecer, clique em Cancelar.** O programa faz isso sozinho, em menos de 0,25 segundo.

### Problema 2: teclas trocadas

Alguns teclados mandam códigos de tecla que o layout em uso não entende. No Geonav ABNT2 com o layout "Brasileiro - Pro", a tecla `/ ?` manda 0x87 e não sai nada. O `hidutil` corrige isso por teclado, mas descobrimos que o ajuste só fica ativo quando é aplicado por um processo com permissão de Acessibilidade: aplicado por um agente comum do launchd, ele aparece gravado no `hidutil property --get` e mesmo assim não funciona. O programa aplica o ajuste e confere no filtro de teclado (`hidutil dump services`, plugin `IOHIDKeyboardFilter`) se ele está ativo de verdade, a cada conexão nova e a cada 30 segundos.

### O que o programa faz e não faz

- Quatro vezes por segundo, procura a janela de pedido de pareamento que cita o nome do seu teclado e aperta Cancelar. Qualquer outra janela é ignorada.
- Se houver ajuste de teclas na configuração, mantém esse ajuste ativo só no teclado configurado. Outros teclados, inclusive o do Mac, não são tocados.
- Não lê o que é digitado e não acessa a internet.
- Registro em `~/Library/Logs/GeonavTeclado.log`.
- Uso medido num MacBook Pro 2018: menos de 1% de um núcleo e uns 3 MB de memória.

### Configuração

Arquivo `~/Library/Application Support/GeonavTeclado/config.json` (o instalador copia o `config.example.json`, que é o do Geonav):

```json
{
  "deviceName": "Geonav",
  "vendorID": 1256,
  "productID": 28705,
  "keyMapping": [["0x87", "0x38"]]
}
```

- `deviceName`: um pedaço do nome do teclado, como aparece no Bluetooth.
- `vendorID` e `productID`: em decimal. Para descobrir, rode `hidutil list` e procure o seu teclado (as duas primeiras colunas, em hexadecimal).
- `keyMapping`: opcional. Pares de códigos de tecla (página 0x07 do padrão HID): o primeiro é o que o teclado manda, o segundo é o que o Mac deve receber. Sem esse campo, o programa só cuida da janela.

### Instalar

Precisa das ferramentas de linha de comando do Xcode (`xcode-select --install`).

```
./install.sh
```

Depois, em **Ajustes do Sistema > Privacidade e Segurança > Acessibilidade**, ligue `geonav-teclado`. Sem essa permissão ele não consegue apertar Cancelar nem ativar o ajuste de teclas.

### Remover

```
./uninstall.sh
```

### Testado em

Teclado Geonav OFTCW02SG (aparece como VendorID 0x04E8, ProductID 0x7021, fabricante "YiChip"), macOS 15 Sequoia, MacBook Pro 2018 (Intel). Outros teclados com o mesmo chip podem ter o mesmo defeito, mas não foram testados.

## English

A small macOS helper for two problems found with a cheap Bluetooth keyboard, the Geonav OFTCW02SG (YiChip chip).

### Problem 1: the keyboard drops every time it wakes up

After about 10 idle minutes the keyboard sleeps. When it wakes, it reconnects using the stored pairing key, but then rejects a read the Mac makes right away (the manufacturer name in the Device Information service). Because of that, macOS shows the **"Connection Request from: (keyboard name)"** window.

- If it is answered with **Connect** (the default button, triggered by Return), the Mac tries to pair again, the keyboard never answers and the link drops 30 seconds later (`SMP timeout`, error 4807 in the macOS log). The only way back is to forget the keyboard and pair from scratch.
- If it is answered with **Cancel**, the Mac keeps the existing encrypted link and the keyboard works normally.

**You can fix it by hand: when the window appears, click Cancel.** This program does it for you in under 0.25 seconds.

### Problem 2: wrong keys

Some keyboards send key codes the active layout does not understand. On the Geonav ABNT2 with the "Brazilian - Pro" layout, the `/ ?` key sends 0x87 and nothing comes out. `hidutil` can remap keys per keyboard, but the mapping only becomes active when it is set by a process with Accessibility permission: set from a plain launchd agent, it shows up in `hidutil property --get` and still does nothing. The program applies the mapping and checks that it is really active in the keyboard filter (`hidutil dump services`, `IOHIDKeyboardFilter` plugin) on every new connection and every 30 seconds.

### What it does and does not do

- Four times per second, it looks for the pairing request window that mentions your keyboard name and presses Cancel. Any other window is ignored.
- If a key mapping is configured, it keeps that mapping active on the configured keyboard only. Other keyboards, including the built-in one, are not touched.
- It does not read what you type and does not use the network.
- Log at `~/Library/Logs/GeonavTeclado.log`.
- Measured on a 2018 MacBook Pro: under 1% of one core and about 3 MB of memory.

### Configuration

File `~/Library/Application Support/GeonavTeclado/config.json` (the installer copies `config.example.json`, which is the Geonav one):

- `deviceName`: part of the keyboard name as shown in Bluetooth settings.
- `vendorID` and `productID`: decimal. Run `hidutil list` and find your keyboard (first two columns, in hex).
- `keyMapping`: optional. Pairs of HID keyboard usage codes (page 0x07): what the keyboard sends, then what the Mac should get. Without it, the program only handles the window.

### Install

Requires the Xcode command line tools (`xcode-select --install`).

```
./install.sh
```

Then turn on `geonav-teclado` in **System Settings > Privacy & Security > Accessibility**.

### Uninstall

```
./uninstall.sh
```

### Tested on

Geonav OFTCW02SG keyboard (reports VendorID 0x04E8, ProductID 0x7021, manufacturer "YiChip"), macOS 15 Sequoia, 2018 MacBook Pro (Intel). Other keyboards with the same chip may have the same bug but were not tested.
