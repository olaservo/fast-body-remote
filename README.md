---
title: fast-body remote
emoji: 🤖
colorFrom: yellow
colorTo: indigo
sdk: static
pinned: false
hf_oauth: true
hf_oauth_expiration_minutes: 480
short_description: Talk to fast-body on your Reachy Mini from a phone
tags:
 - reachy_mini
 - reachy_mini_js_app
---

# fast-body remote

A phone-sized remote for [fast-body](https://github.com/olaservo/fast-body), an embodied fast-agent that runs on a Reachy Mini. Sign in, pick your robot, and you get the conversation: the transcript, a box to type to the robot, a Stop button, the push-to-talk button, the personality picker, the saved conversations with a Forget button, the robot's speaker and mic levels, and which speaker it plays through when the robot runs the audio fork of the daemon. A tool that comes with a widget (MCP Apps) draws it in the transcript. It can also start fast-body if the robot is running something else.

fast-body has to be installed on the robot. This page holds no model, keys or state of its own.

## How it works

The page is plain HTML with the Reachy Mini JS SDK from jsDelivr, built on Pollen's [no-build template](https://huggingface.co/spaces/pollen-robotics/reachy-mini-js-template). The SDK's host shell does the sign-in and the robot picker and connects to the robot over WebRTC.

Everything else is JSON-RPC through the daemon's relay. `apps.status`, `apps.start` and `apps.restart` are answered by the daemon. The speaker and mic levels use the SDK's volume calls, which set the daemon's levels, so they are shared with the desktop app. The rest (`conversation.*`, `listen.*`, `personalities.*`, `choices.answer`, `widgets.*`, `memory.*`, `audio.*`) is forwarded to fast-body's `/rpc` WebSocket, and fast-body's notifications come back the same way. fast-body's README lists the methods. Choosing a speaker restarts fast-body, which opens its audio when it starts.

A widget's HTML comes through the relay as text and runs in a sandboxed iframe with an opaque origin, so it cannot read this page or the sign-in. Its own tool calls go back through `widgets.call`.

fast-body refuses the relay anything that changes what runs on the robot: MCP servers, tokens, and uploading, deleting or installing personality cards. Those stay on fast-body's own page on the robot's network.

Every browser shares the daemon's one connection to the app, so fast-body can't tell when this page goes away. The page releases a held or latched mic itself when you leave.

## Local preview

`python -m http.server` in this folder, then open `http://localhost:8000/`. Sign-in only works on the deployed Space. To drive a robot locally, pass `devToken: { token: "hf_…", userName: "you" }` to `mountHost()` in a copy of `index.html`, and never commit it.

The SDK version is the `SDK` constant in `index.html`. It shares a protocol with the robot's daemon, so keep the daemon up to date. The page says so when the robot's daemon is older than the SDK it loaded.

## SDK updates

`.github/workflows/update-sdk.yml` runs daily. When npm has a newer release of the SDK, `.github/sdk-update/propose.sh` opens a pull request that moves the constant, with the upstream release notes, using the `UPDATE_TOKEN` secret of the `update` environment. ci loads the page in headless Chrome and checks that the SDK still has what the page uses. It does not talk to a robot. When the `REVIEW_ISSUE` repository variable names an issue, the workflow comments there with the pull request and whether the release is a patch or a minor one, which is the email to that issue's subscribers. `.github/workflows/merge-sdk-update.yml` runs hourly and merges the pull request once it has been open for a day with ci passing, which deploys the Space. Closing the pull request within the day stops the update, and that version is not proposed again. When an update merges, older open update pull requests are closed as superseded and the branches are deleted.
