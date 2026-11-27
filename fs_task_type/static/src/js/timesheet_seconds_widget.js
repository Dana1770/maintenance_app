/** @odoo-module **/
/**
 * timesheet_seconds_widget.js
 *
 * Custom field widget for Odoo 17/18 (OWL 2).
 * Stores time as fractional hours (Odoo native) but displays/accepts HH:MM:SS.
 *
 * Registered as: widget="timesheet_seconds"
 * Usage:  <field name="unit_amount" widget="timesheet_seconds"/>
 */

import { registry } from "@web/core/registry";
import { Component, useState, xml } from "@odoo/owl";
import { standardFieldProps } from "@web/views/fields/standard_field_props";

// ── Conversion helpers ────────────────────────────────────────────────────────

/** Fractional hours → "HH:MM:SS" */
function hoursToHMS(hours) {
    const h = parseFloat(hours) || 0;
    const totalSecs = Math.round(Math.abs(h) * 3600);
    const hh = Math.floor(totalSecs / 3600);
    const mm = Math.floor((totalSecs % 3600) / 60);
    const ss = totalSecs % 60;
    return [hh, mm, ss].map((v) => String(v).padStart(2, "0")).join(":");
}

/**
 * Parse user input → fractional hours.
 * Accepts:
 *   "HH:MM:SS"  → hours + minutes + seconds
 *   "HH:MM"     → hours + minutes
 *   plain int ≤ 3600 → treated as seconds
 *   plain float → treated as hours
 *   "1h 30m 45s" style
 */
function hmsToHours(raw) {
    const str = String(raw || "").trim();
    if (!str) return 0;

    // Plain number
    if (/^\d+(\.\d+)?$/.test(str)) {
        const n = parseFloat(str);
        return Number.isInteger(n) && n <= 3600 ? n / 3600 : n;
    }

    // HH:MM:SS or HH:MM
    const colon = str.match(/^(\d+):(\d{1,2})(?::(\d{1,2}))?$/);
    if (colon) {
        const hh = parseInt(colon[1], 10);
        const mm = parseInt(colon[2], 10);
        const ss = colon[3] !== undefined ? parseInt(colon[3], 10) : 0;
        return hh + mm / 60 + ss / 3600;
    }

    // "1h 30m 45s"
    let total = 0;
    const hm = str.match(/(\d+)\s*h/i);
    const mm2 = str.match(/(\d+)\s*m(?!s)/i);
    const sm = str.match(/(\d+)\s*s/i);
    if (hm)  total += parseInt(hm[1], 10);
    if (mm2) total += parseInt(mm2[1], 10) / 60;
    if (sm)  total += parseInt(sm[1], 10) / 3600;
    return total;
}

// ── OWL 2 Component (Odoo 17 / 18) ───────────────────────────────────────────

class TimesheetSecondsField extends Component {
    static props = { ...standardFieldProps };

    static template = xml`
        <t t-if="props.readonly">
            <span class="o_field_widget o_timesheet_seconds">
                <t t-esc="displayValue"/>
            </span>
        </t>
        <t t-else="">
            <input
                type="text"
                class="o_field_widget o_timesheet_seconds o_input"
                t-att-value="state.editing ? state.draft : displayValue"
                t-on-focus="onFocus"
                t-on-input="onInput"
                t-on-blur="onBlur"
                t-on-keydown="onKeydown"
                placeholder="HH:MM:SS"
            />
        </t>
    `;

    setup() {
        this.state = useState({ editing: false, draft: "" });
    }

    get displayValue() {
        return hoursToHMS(this.props.record.data[this.props.name]);
    }

    onFocus(ev) {
        this.state.draft = hoursToHMS(this.props.record.data[this.props.name]);
        this.state.editing = true;
        ev.target.select();
    }

    onInput(ev) {
        this.state.draft = ev.target.value;
    }

    async onBlur(ev) {
        this.state.editing = false;
        const hours = hmsToHours(ev.target.value);
        await this.props.record.update({ [this.props.name]: hours });
    }

    onKeydown(ev) {
        if (ev.key === "Enter") ev.target.blur();
        if (ev.key === "Escape") this.state.editing = false;
    }
}

// ── Register ──────────────────────────────────────────────────────────────────

registry.category("fields").add("timesheet_seconds", {
    component: TimesheetSecondsField,
    supportedTypes: ["float"],
    extractProps({ attrs }) {
        return {
            readonly: attrs.readonly === "1" || attrs.readonly === "True",
        };
    },
});
