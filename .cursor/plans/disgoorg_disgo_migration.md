---
name: disgoorg/disgo Migration
overview: bwmarrin/discordgo から disgoorg/disgo v0.19.2 へ移行し、DAVE (E2EE) プロトコルに対応する。変更対象は go.mod と main.go の Discord 関連部分のみ。malgo/gopus による音声キャプチャ層はそのまま流用する。
todos:
  - id: install-libdave
    content: godave の scripts/ からlibdave を Windows にインストール (PowerShell スクリプト実行)
    status: pending
  - id: update-gomod
    content: go.mod の依存関係を更新 (discordgo削除、disgo/godave/snowflake追加)
    status: pending
  - id: rewrite-main-discord
    content: main.go の Discord 層を書き換え (BotState・グローバル変数・main()・イベントハンドラ)
    status: pending
  - id: rewrite-voice
    content: joinVoiceChannel / leaveVoiceChannel / streamSystemAudio を disgo voice.Conn API に変更
    status: pending
  - id: build-verify
    content: go build でコンパイルを確認しエラーを解消
    status: pending
isProject: false
---

# disgoorg/disgo Migration Plan

## 背景

Discord が 2026年3月1日より DAVE (E2EE/MLS) プロトコルを全ボイス接続に強制した。
現在使用している `pgDora56/richy-discordgo` fork は transport 暗号化 (`aead_aes256_gcm_rtpsize`) には対応しているが DAVE (MLS) には未対応のため、ボイスチャンネル接続時に `close 4017: E2EE/DAVE protocol required` エラーが発生する。

現時点で DAVE に対応している唯一の Go Discord ライブラリが `disgoorg/disgo v0.19.2` のため、こちらへ移行する。

## Architecture Overview

```mermaid
flowchart LR
    subgraph before [Before]
        discordgo["bwmarrin/discordgo\n(richy-discordgo fork)"]
        vc["VoiceConnection\nOpusSend channel"]
    end
    subgraph after [After]
        disgo["disgoorg/disgo v0.19.2"]
        daveConn["voice.Conn\n+ DAVE via godave/libdave"]
        udp["conn.UDP()\nio.Writer"]
    end
    malgo["malgo (loopback capture)"] --> gopus["gopus (Opus encode)"]
    gopus --> vc
    gopus --> udp
```

## API Mapping (主な変換対応表)

- `*discordgo.Session` → `*bot.Client`
- `*discordgo.VoiceConnection` → `voice.Conn` (interface)
- `discordgo.New("Bot token")` → `disgo.New(token, opts...)`
- `session.Open()` → `client.OpenGateway(ctx)`
- `session.AddHandler(f)` → `bot.WithEventListenerFunc(f)`
- `session.ChannelVoiceJoin(gid, cid, ...)` → `conn.Open(ctx, cid, false, false)`
- `v.OpusSend <- opusData` → `conn.UDP().Write(opusData)`
- `v.Speaking(true)` → `conn.SetSpeaking(ctx, voice.SpeakingFlagMicrophone)`
- `v.Disconnect()` → `conn.Close(ctx)`
- `s.ChannelMessageSend(cid, msg)` → `e.CreateMessage(discord.MessageCreate{Content: msg})`
- `s.GuildChannels(gid)` → `e.Client().Rest().GetGuildChannels(gid)`
- `discordgo.ChannelTypeGuildVoice` → `discord.ChannelTypeGuildVoice`
- IDs: `string` → `snowflake.ID` (変換: `snowflake.Parse(str)`)

## 変更ファイル

### Step 0: 前提条件 - libdave のインストール (Windows)

コードの変更より先に、**`libdave` (C++ ライブラリ) のインストールが必要**。

1. `godave` リポジトリをクローン or ブラウザで開く: https://github.com/disgoorg/godave
2. `scripts/` ディレクトリ内の Windows 用 PowerShell スクリプトを実行
3. インストール後、`CGO_ENABLED=1` が有効であること・`pkg-config` のパスが通っていることを確認

### Step 1: `go.mod` の更新

- `github.com/bwmarrin/discordgo v0.29.0` の require を削除
- `replace github.com/bwmarrin/discordgo => github.com/pgDora56/richy-discordgo ...` ディレクティブを削除
- `github.com/gorilla/websocket` の indirect 指定を削除（disgo が内包）
- 以下を追加:
  - `github.com/disgoorg/disgo v0.19.2`
  - `github.com/disgoorg/godave` (latest)
  - `github.com/disgoorg/snowflake/v2`

### Step 2: `main.go` の書き換え

#### BotState 構造体の更新

```go
// Before
type BotState struct {
    sync.RWMutex
    voiceConnection *discordgo.VoiceConnection
    guildID         string
    channelID       string
    audioDeviceName string
    isStreaming     bool
    stopStreaming   chan bool
}

// After
type BotState struct {
    sync.RWMutex
    voiceConn       voice.Conn   // nil チェックで interface nil を使用
    guildID         snowflake.ID // string → snowflake.ID
    channelID       snowflake.ID
    audioDeviceName string
    isStreaming     bool
    stopStreaming   chan bool
}
```

#### グローバル変数の更新

```go
// Before
session *discordgo.Session

// After
client *bot.Client
```

#### main() の書き換え

- `disgo.New()` でクライアントを生成、options として gateway intents・イベントハンドラ・voice manager (DAVE設定) を渡す
- `events.Ready` ハンドラ (`onReady`) で招待 URL 表示 + auto-connect を行う
- `client.OpenGateway(ctx)` でゲートウェイ接続

```go
client, err = disgo.New(config.DiscordToken,
    bot.WithGatewayConfigOpts(gateway.WithIntents(
        gateway.IntentGuildVoiceStates,
        gateway.IntentGuilds,
        gateway.IntentGuildMessages,
        gateway.IntentMessageContent,
    )),
    bot.WithEventListenerFunc(onReady),
    bot.WithEventListenerFunc(messageCreate),
    bot.WithVoiceManagerConfigOpts(
        voice.WithDaveSessionCreateFunc(golibdave.NewSession),
    ),
)
```

#### messageCreate ハンドラのシグネチャ変更

```go
// Before
func messageCreate(s *discordgo.Session, m *discordgo.MessageCreate)

// After
func messageCreate(e *events.MessageCreate)
```

- メンション判定: `e.Message.Author.ID == e.Client().ID()` で自己メッセージ除外
- チャンネルメッセージ送信: `e.CreateMessage(discord.MessageCreate{Content: "..."})`
- GuildChannels 取得: `e.Client().Rest().GetGuildChannels(*e.GuildID())`

#### joinVoiceChannel() の書き換え

```go
func joinVoiceChannel(guildID, channelID snowflake.ID) error {
    conn := client.VoiceManager().CreateConn(guildID)
    ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
    defer cancel()
    if err := conn.Open(ctx, channelID, false, false); err != nil {
        return fmt.Errorf("failed to join voice channel: %w", err)
    }
    // ストリーミング開始...
}
```

#### leaveVoiceChannel() の書き換え

- `botState.stopStreaming <- true` で malgo キャプチャを先に停止
- `conn.Close(ctx)` でボイス接続を切断

#### streamSystemAudio() の書き換え

- 引数: `v *discordgo.VoiceConnection` → `conn voice.Conn`
- `v.Ready` チェック削除 (disgo は `conn.Open()` の中で接続完了を保証)
- `v.Speaking(true)` → `conn.SetSpeaking(ctx, voice.SpeakingFlagMicrophone)`
- `v.OpusSend <- opusData` → `conn.UDP().Write(opusData)`
- `v.Speaking(false)` → `conn.SetSpeaking(ctx, voice.SpeakingFlagNone)`

#### playBeep() を削除

未使用関数のため削除（discordgo 依存）。

#### import に追加

```go
import "C"  // CGO (golibdave に必要)

"github.com/disgoorg/disgo"
"github.com/disgoorg/disgo/bot"
"github.com/disgoorg/disgo/discord"
"github.com/disgoorg/disgo/events"
"github.com/disgoorg/disgo/gateway"
"github.com/disgoorg/disgo/voice"
"github.com/disgoorg/godave/golibdave"
"github.com/disgoorg/snowflake/v2"
```

### Step 3: `version.go`

変更なし。

### Step 4: ビルド確認

```powershell
$env:CGO_ENABLED=1
go build ./...
```

コンパイルエラーが出た場合はエラーメッセージに従って修正する。
