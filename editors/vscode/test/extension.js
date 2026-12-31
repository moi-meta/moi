// Run with VS Code's extension test host, using a fresh user-data directory.
const assert = require("node:assert/strict");
const path = require("node:path");
const vscode = require("vscode");

exports.run = async function () {
    const file = path.resolve(__dirname, "../../../examples/tasks/main.moi");
    const doc = await vscode.workspace.openTextDocument(file);
    await vscode.window.showTextDocument(doc);
    assert.equal(doc.languageId, "moi");
    const ext = vscode.extensions.getExtension("Borderliner.moi-language");
    await ext.activate();
    const commands = await vscode.commands.getCommands(true);
    for (const id of ["moi.replaceLive", "moi.undoLive", "moi.history", "moi.motion"]) {
        assert.ok(commands.includes(id), "live code action registered: " + id);
    }
    const run = vscode.commands.executeCommand;
    const at = (d, s, n) => d.positionAt(d.getText().indexOf(s) + n);
    const defs = await run("vscode.executeDefinitionProvider", doc.uri, at(doc, "view/run", 6));
    const scheme = defs.find(d => d.uri.fsPath.endsWith("view.sls"));
    assert.ok(scheme, "jump to Scheme re-export");
    const lib = await vscode.workspace.openTextDocument(scheme.uri);
    await vscode.window.showTextDocument(lib);
    const refs = await run("vscode.executeReferenceProvider", lib.uri, scheme.range.start);
    assert.ok(refs.some(r => r.uri.fsPath === doc.uri.fsPath), "find the importing app from the library");
    await vscode.window.showTextDocument(doc);
    const list = await run("vscode.executeCompletionItemProvider", doc.uri, at(doc, "task.id", 5));
    assert.ok(list.items.some(x => x.label === "completed?"), "Task fields");
    const hints = await run("vscode.executeSignatureHelpProvider", doc.uri, at(doc, "view/run initial", 9));
    assert.ok(hints.signatures[0].label.includes("initial update view"), "signature");
    const hover = async (s, n) => {
        const info = await run("vscode.executeHoverProvider", doc.uri, at(doc, s, n));
        return info.flatMap(h => h.contents).map(c => c.value || c).join("\n");
    };
    const contents = await hover("ui/text", 5);
    assert.match(contents, /Stable SDK interface/);
    assert.match(await hover("moi/ui", 4), /Stable SDK interface/);
    assert.match(contents, /ui\/text string[\s\S]*Returns[\s\S]*Example[\s\S]*ui\/text "Today"/);
    assert.doesNotMatch(contents, /expansion|define-syntax|gensym/i);
    assert.match(await hover("ui/column", 4), /automatic keys/i);
    assert.match(await hover("ui/each", 4), /key is required/i);
    assert.match(await hover("key task.id", 1), /automatic identity/i);
    assert.match(await hover("font-size", 3), /font-size :title/);
    assert.match(await hover("view/run", 6), /view\/run initial update view[\s\S]*Example/);
    assert.match(await hover("list", 2), /list value[\s\S]*proper list[\s\S]*Example/);
    assert.match(await hover("import", 3), /import import-set[\s\S]*prelude/);
    assert.match(await hover("open", 2), /open library\/path[\s\S]*directly/);
    const pos = at(doc, "ui/text", 5);
    vscode.window.activeTextEditor.selection = new vscode.Selection(pos, pos);
    await run("moi.expand");
    const expanded = vscode.window.activeTextEditor.document;
    assert.notEqual(expanded.uri.toString(), doc.uri.toString());
    assert.match(expanded.getText(), /label/);
    const sona = path.resolve(__dirname, "../../../examples/sona/sona");
    const app = await vscode.workspace.openTextDocument(path.join(sona, "app.moi"));
    await vscode.window.showTextDocument(app);
    const checkHover = async (target, marker, offset, expected) => {
        const info = await run("vscode.executeHoverProvider", target.uri, at(target, marker, offset));
        assert.match(info.flatMap(h => h.contents).map(c => c.value || c).join("\n"), expected);
    };
    for (const name of ["moi/view", "moi/layout", "moi/files", "moi/canvas", "moi/async"]) {
        const links = await run("vscode.executeDefinitionProvider", app.uri, at(app, name, 5));
        assert.ok(links.some(link => link.uri.path.endsWith("/" + name + ".sls")), name);
    }
    await checkHover(app, "suppress-greeting", 3, /startup banner/);
    const artwork = await vscode.workspace.openTextDocument(path.join(sona, "art.moi"));
    await checkHover(artwork, "clip-rounded", 4, /clip-rounded bounds radius\)[\s\S]*rounded corners/);
    await checkHover(app, "(on :worker [:save-music", 2, /literal tag/);
    await checkHover(app, "when saved?", 2, /guard once/);
    await checkHover(app, "=> (deck-update", 1, /last expression/);
    const guard = await run("vscode.executeDefinitionProvider", app.uri, at(app, "when saved?", 7));
    assert.ok(guard.some(link => link.range.start.isEqual(at(app, ":save-music :done saved?", 18))), "event guard binding");
    await checkHover(app, "playback/volume!", 10, /player volume/);
    await checkHover(app, "(deck-update ", 3, /deck-update record \{\.field value[\s\S]*Returns[\s\S]*Example/);
    await checkHover(doc, "(Task-new", 2, /Task-new[\s\S]*named fields[\s\S]*immutable/);
    const card = await vscode.workspace.openTextDocument(path.join(path.dirname(file), "tasks/card.moi"));
    await vscode.window.showTextDocument(card);
    await checkHover(card, "Task-update", 3, /Copy a `Task` record/);
    const title = await run("vscode.executeDefinitionProvider", card.uri, at(card, "ui/text task.title", 10));
    assert.ok(title.some(link => link.range.start.isEqual(at(card, "task-card [task]", 11))), "record parameter binding");
    const root = await run("vscode.executeDefinitionProvider", app.uri, at(app, "    moi", 5));
    assert.ok(root.some(link => link.uri.path.endsWith("/scheme/moi.sls")), "root SDK import");
    const pin = require(path.join(sona, "../moi.json")).dependencies["moi-mpv"];
    const playback = await run("vscode.executeDefinitionProvider", app.uri, at(app, "moi-playback:playback", 5));
    assert.ok(playback.some(link => link.uri.path.endsWith("/moi-playback.sls")), "playback package");
    const mpv = path.resolve(sona, "../../../build/editor-packages", pin.sha256, "moi-mpv.sls");
    if (require("node:fs").existsSync(mpv)) {
        const links = await run("vscode.executeDefinitionProvider", app.uri, at(app, "moi-mpv:mpv", 1));
        assert.ok(links.some(link => link.uri.fsPath === vscode.Uri.file(mpv).fsPath), "pinned mpv");
        await checkHover(app, "mpv/set-player-muted!", 5, /Mute or unmute audio/);
    }
    const sharing = await vscode.workspace.openTextDocument(path.resolve(__dirname, "../../../examples/reading.moi"));
    await vscode.window.showTextDocument(sharing);
    await checkHover(sharing, "share/offer!", 8, /fallback.*copy.*email/);
    const ink = await vscode.workspace.openTextDocument(path.resolve(__dirname, "../../../examples/ink/main.moi"));
    await vscode.window.showTextDocument(ink);
    await checkHover(ink, "input/watch!", 8, /observe.*consume/);
    await checkHover(ink, "input/snapshot!", 8, /held state/);
    const stride = await vscode.workspace.openTextDocument(path.resolve(__dirname, "../../../examples/stride/main.moi"));
    await vscode.window.showTextDocument(stride);
    await checkHover(stride, "frame/every", 7, /active seconds/);
    const simulation = await vscode.workspace.openTextDocument(path.resolve(__dirname, "../../../examples/stride/stride/model.moi"));
    await vscode.window.showTextDocument(simulation);
    await checkHover(simulation, "frame/advance", 8, /catch-up limit/);
    const proof = await vscode.workspace.openTextDocument(path.resolve(__dirname, "../../../examples/proof.moi"));
    await vscode.window.showTextDocument(proof);
    await checkHover(proof, "canvas/screenshot", 10, /PNG encoding/);
    await checkHover(proof, "canvas/texture-budgets!", 10, /RGBA8/);
    const editor = await vscode.workspace.openTextDocument(path.resolve(__dirname, "../../../examples/editor.moi"));
    await vscode.window.showTextDocument(editor);
    await checkHover(editor, "view/semantic-group", 9, /AT-SPI.*AppKit/);
    await checkHover(editor, "view/live-region", 9, /announcement.*experimental/);
    const collection = await vscode.workspace.openTextDocument(path.join(sona, "collection.moi"));
    await vscode.window.showTextDocument(collection);
    await checkHover(collection, "ui/lazy-column", 6, /visible rows[\s\S]*item-key/);
    await checkHover(collection, "item-key", 4, /stable unique ID/);
    const props = await run("vscode.executeCompletionItemProvider", collection.uri, at(collection, "item-key", 4));
    assert.ok(props.items.some(x => x.label === "item-key"), "list item identity completion");
    await checkHover(collection, "(at ", 2, /at x y width height el[\s\S]*positioned element/);
    const subtitles = await vscode.workspace.openTextDocument(path.resolve(sona, "subtitles.moi"));
    await vscode.window.showTextDocument(subtitles);
    await checkHover(subtitles, "documents/copy!", 11, /byte limit[\s\S]*partial[\s\S]*Returns[\s\S]*byte count/);
    const codec = await vscode.workspace.openTextDocument(path.resolve(sona, "../../../tests/fixtures/base64/main.moi"));
    await checkHover(codec, "base64/encode ", 9, /RFC 4648[\s\S]*:url/);
    await checkHover(codec, "base64/update!", 9, /offset count[\s\S]*complete groups/);
    await checkHover(codec, "base64/finish!", 9, /incomplete final quartets/);
    const findPage = await vscode.workspace.openTextDocument(path.resolve(sona, "../../folio/folio/view.moi"));
    await checkHover(findPage, "on-shortcut", 4, /primary[\s\S]*IME/);
    const notebook = await vscode.workspace.openTextDocument(path.resolve(sona, "../../folio/main.moi"));
    await checkHover(notebook, "view/request-focus", 7, /moi\/with-effects[\s\S]*after layout/);
    const folio = await vscode.workspace.openTextDocument(path.resolve(sona, "../../folio/folio/model.moi"));
    await vscode.window.showTextDocument(folio);
    await checkHover(folio, "i18n/ascii-digits", 8, /search keys[\s\S]*Returns[\s\S]*Example/);
    const digits = await run("vscode.executeDefinitionProvider", folio.uri, at(folio, "i18n/ascii-digits", 8));
    assert.ok(digits.some(link => link.uri.path.endsWith("/moi-i18n.sls")), "pinned digit helper");
    const darkroom = await vscode.workspace.openTextDocument(path.resolve(sona, "../../darkroom/main.moi"));
    await vscode.window.showTextDocument(darkroom);
    await checkHover(darkroom, "imaging/blur", 9, /alpha-weighted[\s\S]*Returns[\s\S]*16384[\s\S]*Example/);
    await checkHover(darkroom, "imaging/composite", 11, /left top opacity[\s\S]*negative offsets[\s\S]*Returns/);
    await checkHover(darkroom, "imaging/decode-to-fit", 11, /output-pixels source-pixels[\s\S]*EXIF[\s\S]*over-budget/);
    await checkHover(darkroom, "imaging/copy-regions", 11, /background regions[\s\S]*transparent pixels/);
    const piece = await run("vscode.executeDefinitionProvider", darkroom.uri, at(darkroom, "imaging/region", 10));
    assert.ok(piece.some(link => link.uri.path.endsWith("/moi-imaging.sls")), "imaging region resolves independently of canvas/region");
    const matrix = await run("vscode.executeDefinitionProvider", darkroom.uri, at(darkroom, "imaging/color-matrix", 10));
    assert.ok(matrix.some(link => link.uri.path.endsWith("/moi-imaging.sls")), "pinned color transform");
    const agenda = await vscode.workspace.openTextDocument(path.resolve(sona, "../../daybreak/day/agenda.moi"));
    await vscode.window.showTextDocument(agenda);
    const regionHelp = /canvas\/region key bounds body[\s\S]*live inspector[\s\S]*Returns[\s\S]*Example[\s\S]*canvas\/rounded-rect/;
    await checkHover(agenda, "(canvas/region 'title", 0, regionHelp);
    await checkHover(agenda, "canvas/region 'category", 6, regionHelp);
    await checkHover(agenda, "(place 54", 3, /place x width el[\s\S]*long press[\s\S]*Returns[\s\S]*Example/);
    const model = await vscode.workspace.openTextDocument(path.join(path.dirname(agenda.uri.fsPath), "model.moi"));
    await vscode.window.showTextDocument(model);
    await checkHover(model, "forms/validate-fields", 7, /declaration order[\s\S]*Returns[\s\S]*forms\/required/);
    const macro = await run("vscode.executeDefinitionProvider", model.uri, at(model, "forms/validate-fields", 9));
    assert.ok(macro.some(link => link.uri.path.endsWith("/moi-forms.sls")), "package macro definition");
    const place = await run("vscode.executeDefinitionProvider", agenda.uri, at(agenda, "(place 54", 3));
    assert.ok(place.some(link => link.uri.fsPath === agenda.uri.fsPath &&
        link.range.start.isEqual(at(agenda, "defview place", "defview ".length))), "nested view");
    const signals = await vscode.workspace.openTextDocument(path.resolve(sona, "../../signals.moi"));
    await vscode.window.showTextDocument(signals);
    await checkHover(signals, "defmemo", 3, /memoized view[\s\S]*Example/);
    await checkHover(signals, "@caption", 3, /computed cell/);
    const edit = await run("vscode.executeDocumentRenameProvider", signals.uri,
        at(signals, "@clicks", 2), "tapCount");
    const replacements = edit.get(signals.uri);
    assert.equal(replacements.length, 3, "signal definition, tracked read and update");
    assert.ok(replacements.every(e => signals.getText(e.range) === "clicks" &&
        e.newText === "tapCount"), "preserve signal marker");
    const cells = await run("vscode.executeDefinitionProvider", signals.uri, at(signals, "@clicks", 2));
    assert.ok(cells.some(link => link.uri.fsPath === signals.uri.fsPath &&
        link.range.start.isEqual(at(signals, "defsignal clicks", "defsignal ".length))), "signal read");
    const booking = await vscode.workspace.openTextDocument(path.resolve(__dirname, "../../../tests/control-form.moi"));
    await vscode.window.showTextDocument(booking);
    await checkHover(booking, "ui/form", 5, /moi-forms[\s\S]*invalid field/);
    await checkHover(booking, "ui/combobox", 5, /on-select[\s\S]*Escape/);
    const fieldProps = await run("vscode.executeCompletionItemProvider", booking.uri, at(booking, "on-select", 6));
    assert.ok(fieldProps.items.some(x => x.label === "on-select"), "suggestion event completion");
    const cases = await vscode.workspace.openTextDocument(path.resolve(__dirname, "../../../examples/daybreak/tests/model.moi"));
    await vscode.window.showTextDocument(cases);
    await checkHover(cases, "screen/tap!", 8, /center of the keyed node/);
    await checkHover(cases, "with-fixture", 5, /cleanup expression/);
    await checkHover(cases, "expect-raises", 5, /Unexpected exceptions/);
    const report = await vscode.workspace.openTextDocument(path.resolve(__dirname, "../../../examples/tally/tally/exports.moi"));
    await vscode.window.showTextDocument(report);
    await checkHover(report, "csv/write-safe-row!", 6, /apostrophe/);
    await checkHover(report, "dt/format-date", 5, /fa-IR/);
    await checkHover(report, "dt/utc", 4, /scheme\s+dt\/utc\s/);
    await checkHover(report, "pdf/write-report", 8, /512 pages/);
    if (process.env.MOI_EDITOR_FEATURE_PROJECT) {
        const sample = await vscode.workspace.openTextDocument(path.join(process.env.MOI_EDITOR_FEATURE_PROJECT, "main.moi"));
        await vscode.window.showTextDocument(sample);
        await checkHover(sample, "multicast/listen", 11, /--features multicast[\s\S]*Returns[\s\S]*Example/);
        const links = await run("vscode.executeDefinitionProvider", sample.uri, at(sample, "multicast/listen", 11));
        assert.ok(links.some(link => link.uri.path.endsWith("/moi-network/multicast.sls")), "feature definition");
    }
    if (process.env.MOI_EDITOR_CRYPTO_PROJECT) {
        const sample = await vscode.workspace.openTextDocument(path.join(process.env.MOI_EDITOR_CRYPTO_PROJECT, "main.moi"));
        await vscode.window.showTextDocument(sample);
        await checkHover(sample, "crypto/sha256-update!", 10, /state data offset count[\s\S]*zero-based slice/);
        await checkHover(sample, "crypto/sha256-port", 9, /64 KiB[\s\S]*leaves it open/);
        const links = await run("vscode.executeDefinitionProvider", sample.uri, at(sample, "crypto/sha256-finish!", 10));
        assert.ok(links.some(link => link.uri.path.endsWith("/moi-crypto.sls")), "SHA-256 definition");
    }
    const reading = await vscode.workspace.openTextDocument(path.resolve(__dirname, "../../../examples/reading.moi"));
    await vscode.window.showTextDocument(reading);
    await checkHover(reading, "system/preference", 9, /text-scale[\s\S]*unknown[\s\S]*setting is off/);
    const preferenceDefs = await run("vscode.executeDefinitionProvider", reading.uri, at(reading, "system/preference", 9));
    assert.ok(preferenceDefs.some(link => link.uri.path.endsWith("/system.sls")), "System preference definition");
    const characters = await vscode.workspace.openTextDocument(path.resolve(__dirname, "../../../examples/characters/main.moi"));
    await vscode.window.showTextDocument(characters);
    await checkHover(characters, "canvas/shape-text", 9, /single line[\s\S]*render thread/);
    await checkHover(characters, "canvas/draw-text-path", 10, /baseline points[\s\S]*offset/);
    const pathDefinitions = await run("vscode.executeDefinitionProvider", characters.uri, at(characters, "canvas/draw-text-path", 10));
    assert.ok(pathDefinitions.some(link => link.uri.path.endsWith("/canvas.sls")), "Path drawing definition");
    if (process.env.MOI_EDITOR_SETTINGS_PROJECT) {
        const sample = await vscode.workspace.openTextDocument(path.join(process.env.MOI_EDITOR_SETTINGS_PROJECT, "main.moi"));
        await vscode.window.showTextDocument(sample);
        await checkHover(sample, "legacy/read!", 8, /selected preferences[\s\S]*desktop/);
        await checkHover(sample, "legacy/import-once", 9, /Never writes Android preferences/);
        const links = await run("vscode.executeDefinitionProvider", sample.uri, at(sample, "legacy/field", 8));
        assert.ok(links.some(link => link.uri.path.endsWith("/moi-settings/shared-preferences.sls")), "SharedPreferences definition");
    }
    if (process.env.MOI_EDITOR_BLUETOOTH_PROJECT) {
        const sample = await vscode.workspace.openTextDocument(path.join(process.env.MOI_EDITOR_BLUETOOTH_PROJECT, "main.moi"));
        await vscode.window.showTextDocument(sample);
        await checkHover(sample, "bluetooth/pair!", 11, /user consent[\s\S]*BLUETOOTH\\?_CONNECT/);
        await checkHover(sample, "bluetooth/open-settings!", 13, /handoff/);
        const links = await run("vscode.executeDefinitionProvider", sample.uri, at(sample, "bluetooth/pair!", 11));
        assert.ok(links.some(link => link.uri.path.endsWith("/moi-bluetooth.sls")), "Bluetooth pairing definition");
    }
    if (process.env.MOI_EDITOR_NETWORK_PROJECT) {
        const echo = await vscode.workspace.openTextDocument(path.join(process.env.MOI_EDITOR_NETWORK_PROJECT, "main.moi"));
        await vscode.window.showTextDocument(echo);
        for (const [name, expected] of [
            ["tls/profile", /lifetime roots chain key[\s\S]*PKCS\\?#8[\s\S]*--features tls/],
            ["tls/perform-with", /profile work seconds connect-seconds family[\s\S]*fresh handshake[\s\S]*--features tls/],
            ["tls/resumed?", /actually resumed[\s\S]*--features tls/],
            ["tls/peer-chain", /leaf-first[\s\S]*--features tls/],
            ["tls/forget-sessions!", /cache[\s\S]*--features tls/],
            ["tls/dispose!", /Retire[\s\S]*--features tls/],
            ["tls/version", /tls1\.3[\s\S]*--features tls/],
            ["tls/alpn", /protocol string[\s\S]*--features tls/],
            ["tcp/resolve", /host family seconds[\s\S]*without opening a socket[\s\S]*--features tcp/],
            ["tcp/perform", /connect-seconds family[\s\S]*async\/cancel[\s\S]*--features tcp/],
            ["tcp/read!", /limit seconds[\s\S]*eof-object\?/],
            ["tcp/write-all!", /accepted locally[\s\S]*acknowledgement/],
            ["cost/perform", /unmetered[\s\S]*--features cost/]
        ]) {
            await checkHover(echo, name, 6, expected);
            const links = await run("vscode.executeDefinitionProvider", echo.uri, at(echo, name, 6));
            const module = name.split("/")[0];
            assert.ok(links.some(link => link.uri.path.endsWith("/moi-network/" + module + ".sls")), name);
        }
    }
    if (process.env.MOI_EDITOR_REPORT) {
        require("node:fs").writeFileSync(process.env.MOI_EDITOR_REPORT, "PASS");
    }
    console.log("PASS VS Code moi activation, Scheme round trip, completion, hover and signatures");
};
