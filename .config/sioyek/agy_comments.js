function encode_hex_utf8(str) {
    let utf8 = unescape(encodeURIComponent(str));
    let hex = "";
    for (let i = 0; i < utf8.length; i++) {
        hex += utf8.charCodeAt(i).toString(16).padStart(2, "0");
    }
    return hex;
}

function run_comment_helper(action, payload) {
    let hex = encode_hex_utf8(JSON.stringify(payload));
    sioyek_api.run_macro_on_main_thread(
        "execute('python3 /home/carlesoctav/.config/sioyek/sioyek_comment.py " + action + " " + hex + "')",
        true
    );
}

function submit_comment(cur, tmp_image) {
    let comment = sioyek.show_text_prompt("Comment");
    if (!comment || comment.trim() === "") {
        if (tmp_image) {
            run_comment_helper("clean", { tmp_image: tmp_image });
        }
        return;
    }

    let payload = {
        document_path: cur.document_path,
        page: cur.page_number + 1,
        quote: cur.selected_text || "",
        comment: comment
    };
    if (tmp_image) {
        payload.tmp_image = tmp_image;
    }
    run_comment_helper("add", payload);
}

function comment_text() {
    let cur = sioyek_api.get_json_state();
    if (!cur.document_path) return;
    submit_comment(cur, null);
}

function comment_throwaway() {
    let cur = sioyek_api.get_json_state();
    if (!cur.document_path) return;
    let comment = sioyek.show_text_prompt("Comment");
    if (!comment || comment.trim() === "") return;

    let quote = (cur.selected_text || "").trim();
    let lines = [
        "<comments>",
        '  <context file="' + cur.document_path + '" page="' + (cur.page_number + 1) + '">'
    ];
    if (quote !== "") {
        lines.push("    <quote>" + quote + "</quote>");
    }
    lines.push("  </context>");
    lines.push('  <comment from="carlesoctav">' + comment.trim() + "</comment>");
    lines.push("</comments>");
    sioyek_api.copy_text_to_clipboard(lines.join("\n"));
}

function comment_screenshot() {
    let cur = sioyek_api.get_json_state();
    if (!cur.document_path) return;
    let tmp_image = "/tmp/sioyek_snap_" + Date.now() + ".png";
    sioyek_api.framebuffer_screenshot_js(tmp_image, {
        x0: 0,
        y0: 0,
        x1: cur.window_width,
        y1: cur.window_height
    });
    submit_comment(cur, tmp_image);
}

function yank_comments() {
    let cur = sioyek_api.get_json_state();
    if (!cur.document_path) return;
    run_comment_helper("yank", { document_path: cur.document_path });
}

function new_comments() {
    let cur = sioyek_api.get_json_state();
    if (!cur.document_path) return;
    run_comment_helper("new", { document_path: cur.document_path });
}

function edit_comments() {
    let cur = sioyek_api.get_json_state();
    if (!cur.document_path) return;
    run_comment_helper("edit", { document_path: cur.document_path });
}
