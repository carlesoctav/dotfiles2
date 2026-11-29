function overview_to_peek() {
    let cur = sioyek_api.get_json_state();
    if (!("overview" in cur)) {
        return;
    }

    let ov = cur.overview;
    let all = JSON.parse(sioyek.get_state_json());
    let saved_id = sioyek_api.get_variable("peek_window_id");
    let target_win = (saved_id !== undefined && saved_id !== null && Number(saved_id) !== cur.window_id)
        ? all.find(w => w.window_id === Number(saved_id))
        : null;

    if (target_win) {
        let target = { y_offset: ov.y_offset };
        if (ov.document_path !== target_win.document_path) {
            target.document_path = ov.document_path;
        }
        let escaped = JSON.stringify(target)
            .replace(/\\/g, "\\\\")
            .replace(/'/g, "\\'");
        sioyek_api.run_macro_on_main_thread(
            "set_state_json('" + escaped + "')",
            true,
            target_win.window_id
        );
        sioyek.close_overview();
    } else {
        let before_ids = new Set(all.map(w => w.window_id));
        sioyek.goto_overview();
        sioyek.new_window();
        sioyek.prev_state();
        let after = JSON.parse(sioyek.get_state_json());
        let created = after.find(w => !before_ids.has(w.window_id));
        if (created) {
            sioyek_api.set_variable("peek_window_id", created.window_id);
            sioyek_api.run_macro_on_main_thread(
                "set_status_string('[PEEK]')",
                false,
                created.window_id
            );
        }
    }
}

function link_to_peek() {
    sioyek.close_overview();
    sioyek.overview_link();
    overview_to_peek();
}

function smart_jump_to_peek() {
    sioyek.close_overview();
    sioyek.keyboard_overview();
    overview_to_peek();
}

function cursor_to_peek() {
    sioyek.close_overview();
    sioyek.overview_under_cursor();
    overview_to_peek();
}
