import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart' show debugPrint;
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

class WorksheetPdfService {

  static Future<void> generateAndShare({
    required Map<String, dynamic> worksheetValues,
    required Map<String, dynamic> task,
    required Object context,
    Map<String, dynamic>? fieldDefs,
  }) async {
    final Uint8List bytes;
    if (fieldDefs != null && fieldDefs.isNotEmpty) {
      bytes = await _buildGenericPdf(worksheetValues, fieldDefs, task);
    } else {
      bytes = await _buildElevatorPdf(worksheetValues, task);
    }
    final dir  = await getTemporaryDirectory();
    final name = (task['name'] ?? 'worksheet')
        .toString().replaceAll(RegExp(r'[^\w\s-]'), '').trim();
    final file = File('${dir.path}/$name-checksheet.pdf');
    await file.writeAsBytes(bytes);
    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/pdf')],
      text: 'Maintenance Check Sheet — $name',
    );
  }

  // Remove Arabic, keep English only
  static String _eng(String s) {
    final c = s
        .replaceAll(RegExp(r'[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF]+'), '')
        .replaceAll(RegExp(r'\s*[—–]+\s*'), ' ')
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();
    return c.isEmpty ? s.replaceAll(RegExp(r'[^\x00-\x7F]+'), '').trim() : c;
  }

  static bool _b(Map<String, dynamic> vals, String k) {
    final v = vals[k];
    if (v == true) return true;
    if (v == false || v == null) return false;
    return v.toString().toLowerCase() == 'true';
  }

  static String _s(Map<String, dynamic> vals, String k) {
    final v = vals[k];
    if (v == null || v == false) return '';
    if (v == true) return 'Yes';
    return v.toString();
  }

  static Future<pw.ImageProvider?> _loadLogo() async {
    try {
      final b = await rootBundle.load('assets/alqased_logo.png');
      return pw.MemoryImage(b.buffer.asUint8List());
    } catch (_) { return null; }
  }

  static pw.Widget _header(pw.ImageProvider? logo) => pw.Container(
    decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.5)),
    child: pw.Row(children: [
      if (logo != null)
        pw.Container(
          width: 30 * PdfPageFormat.mm,
          height: 15 * PdfPageFormat.mm,
          padding: const pw.EdgeInsets.all(3),
          decoration: pw.BoxDecoration(
              border: pw.Border(right: const pw.BorderSide(width: 0.5))),
          child: pw.Center(child: pw.Image(logo, fit: pw.BoxFit.contain))),
      pw.Expanded(child: pw.Center(child: pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 6),
        child: pw.Text('Al Qased Maintenance Check Sheet',
          style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold))))),
    ]),
  );

  static pw.Widget _sec(String title) => pw.Container(
    decoration: pw.BoxDecoration(
      color: PdfColors.grey300,
      border: pw.Border.all(width: 0.5)),
    padding: const pw.EdgeInsets.symmetric(vertical: 2),
    child: pw.Center(child: pw.Text(title,
      style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold))),
  );

  static pw.TableRow _mrow(String l, String r) => pw.TableRow(children: [
    pw.Padding(padding: const pw.EdgeInsets.all(2),
      child: pw.Text(l, style: const pw.TextStyle(fontSize: 7))),
    pw.Padding(padding: const pw.EdgeInsets.all(2),
      child: pw.Text(r, style: const pw.TextStyle(fontSize: 7))),
  ]);

  static pw.Widget _cbCell(int no, String label, bool checked) =>
    pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Expanded(child: pw.Text('$no. ${_eng(label)}',
            style: const pw.TextStyle(fontSize: 6.5))),
          pw.Container(
            width: 10, height: 10,
            decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.8)),
            child: checked
              ? pw.Center(child: pw.Text('v',
                  style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)))
              : null),
          pw.SizedBox(width: 2),
        ],
      ),
    );

  static pw.Widget _cbTable(List<List<dynamic>> items) {
    final rows = <pw.TableRow>[];
    for (int i = 0; i < items.length; i += 2) {
      final l = items[i];
      final r = i + 1 < items.length ? items[i + 1] : null;
      rows.add(pw.TableRow(children: [
        _cbCell(l[0] as int, l[1] as String, l[2] as bool),
        r != null ? _cbCell(r[0] as int, r[1] as String, r[2] as bool) : pw.SizedBox(),
      ]));
    }
    return pw.Table(
      border: pw.TableBorder.all(width: 0.25),
      columnWidths: const {0: pw.FlexColumnWidth(), 1: pw.FlexColumnWidth()},
      children: rows,
    );
  }

  static pw.Widget _sigCell(String label, String name) =>
    pw.Padding(padding: const pw.EdgeInsets.all(4),
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Text('$label: $name', style: const pw.TextStyle(fontSize: 7)),
        pw.SizedBox(height: 18),
        pw.Text('Signature: _______________', style: const pw.TextStyle(fontSize: 7)),
      ]));

  // Generic PDF for any template
  static Future<Uint8List> _buildGenericPdf(
    Map<String, dynamic> vals,
    Map<String, dynamic> fieldDefs,
    Map<String, dynamic> task,
  ) async {
    final pdf  = pw.Document();
    final logo = await _loadLogo();

    final partnerRaw = task['partner_id'];
    final clientName = partnerRaw is List && partnerRaw.length > 1
        ? partnerRaw[1].toString() : '';
    final taskName = task['name']?.toString() ?? '';

    const skipKeys = {'x_name', 'x_studio_sequence', 'id'};
    final boolRows  = <List<dynamic>>[];
    final textEntries = <MapEntry<String, Map>>[];

    int no = 1;
    fieldDefs.forEach((fname, defRaw) {
      if (skipKeys.contains(fname)) return;
      final def   = defRaw as Map;
      final ftype = def['type']?.toString() ?? 'char';
      final label = def['string']?.toString() ?? fname;
      if (ftype == 'boolean') {
        boolRows.add([no++, label, _b(vals, fname)]);
      } else if (!['one2many', 'many2many', 'many2one'].contains(ftype)) {
        textEntries.add(MapEntry(fname, def));
      }
    });

    debugPrint('[PDF] checked: ${boolRows.where((r) => r[2] == true).length}/${boolRows.length}');

    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(10 * PdfPageFormat.mm),
      build: (ctx) {
        final w = <pw.Widget>[
          _header(logo),
          pw.Table(
            border: pw.TableBorder.all(width: 0.5),
            columnWidths: const {0: pw.FlexColumnWidth(), 1: pw.FlexColumnWidth()},
            children: [_mrow('Task: $taskName', 'Client: $clientName')],
          ),
        ];

        final displayText = textEntries.where((e) => _s(vals, e.key).isNotEmpty).toList();
        if (displayText.isNotEmpty) {
          w.add(_sec('General Information'));
          final rows = <pw.TableRow>[];
          for (int i = 0; i < displayText.length; i += 2) {
            final l = displayText[i];
            final r = i + 1 < displayText.length ? displayText[i + 1] : null;
            rows.add(_mrow(
              '${_eng(l.value['string']?.toString() ?? l.key)}: ${_s(vals, l.key)}',
              r != null ? '${_eng(r.value['string']?.toString() ?? r.key)}: ${_s(vals, r.key)}' : '',
            ));
          }
          w.add(pw.Table(
            border: pw.TableBorder.all(width: 0.5),
            columnWidths: const {0: pw.FlexColumnWidth(), 1: pw.FlexColumnWidth()},
            children: rows,
          ));
        }

        if (boolRows.isNotEmpty) {
          w.add(_sec('Inspection Checklist'));
          w.add(_cbTable(boolRows));
        }

        w.add(pw.Container(
          decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.5)),
          padding: const pw.EdgeInsets.all(4),
          constraints: const pw.BoxConstraints(minHeight: 25),
          child: pw.Text('Remarks:', style: const pw.TextStyle(fontSize: 7)),
        ));

        w.add(pw.Table(
          border: pw.TableBorder.all(width: 0.5),
          columnWidths: const {
            0: pw.FlexColumnWidth(), 1: pw.FlexColumnWidth(), 2: pw.FlexColumnWidth()},
          children: [pw.TableRow(children: [
            _sigCell('Technician', ''),
            _sigCell('Client', clientName),
            _sigCell('Checked by', ''),
          ])],
        ));

        return w;
      },
    ));

    return pdf.save();
  }

  // Elevator-specific hardcoded PDF (template_5)
  static Future<Uint8List> _buildElevatorPdf(
    Map<String, dynamic> vals,
    Map<String, dynamic> task,
  ) async {
    final pdf  = pw.Document();
    final logo = await _loadLogo();
    bool v(String k)   => _b(vals, k);
    String s(String k) => _s(vals, k);
    final partnerRaw = task['partner_id'];
    final clientName = partnerRaw is List && partnerRaw.length > 1
        ? partnerRaw[1].toString() : '';

    final mr = [[1,'Machine Room Cleaning',v('x_studio_1_machine_room_cleaning_')],[2,'A/C @ timer condition',v('x_studio_2_ac_timer_condition_')],[3,'TRM Thermostat Status',v('x_studio_3_trm_thermostat_status_')],[4,'TRM Gear Box Oil Status',v('x_studio_4_trm_gear_box_oil_status_')],[5,'TRM Main Sheave/Rope Guard Status',v('x_studio_5_trm_main_sheaverope_guard_status_')],[6,'OLTimer, Auxilury Contactor Status',v('x_studio_6_oltimer_auxilury_contactor_status_')],[7,'TRM Diverter Sheave Greasing',v('x_studio_7_trm_diverter_sheave_greasing_status_')],[8,'TRM Brake Status',v('x_studio_8_trm_brake_status_')],[9,'Governor Pully & Switch',v('x_studio_9_governor_pully_switch_')],[10,'Contractors & Relays',v('x_studio_10_contractors_relays_')],[11,'Main Circuit Breaker Status',v('x_studio_11_main_circuit_breaker_status_')],[12,'Control PCBs Status',v('x_studio_12_control_pcbs_status_')],[13,'Rectifier Status',v('x_studio_13_rectifier_status_')],[14,'ARD & ARD Battery',v('x_studio_14_ard_ard_battery_')]];
    final sh = [[15,'Car Top/Car Ceiling Clean',v('x_studio_15_car_topcar_ceiling_clean_')],[16,'Guide Rails Lubricating & Oil',v('x_studio_16_guide_rails_lubricating_oil_status_')],[17,'Car Out Door Contact Status',v('x_studio_17_car_out_door_contact_status_')],[18,'Final Limit Switches (UP & DN)',v('x_studio_18_final_limit_switches_status_up_dn_')],[19,'Car & Cwt Guide Shoes',v('x_studio_19_car_cwt_guide_shoes_status_')],[20,'Safety Gear/Block Safety Status',v('x_studio_20_safety_gearblock_safety_status_')],[21,'Car Door-Out Door Rolers Status',v('x_studio_21_car_door_out_door_rolers_status_')],[22,'Door Locks Status',v('x_studio_22_door_locks_status_')],[23,'Car Door-Out Door Shoes Status',v('x_studio_23_car_door_out_door_shoes_status_')],[24,'Car & Out doors Panel',v('x_studio_24_car_out_doors_panel_')],[25,'LOP Call & Indicators',v('x_studio_25_lop_call_indicators_')],[26,'Photocell Status',v('x_studio_26_photocell_status_')],[27,'Door Spring',v('x_studio_27_door_spring_')],[28,'Door Closer Device Status',v('x_studio_28_door_closer_device_status_')],[29,'Door Motor Status',v('x_studio_29_door_motor_status_')],[30,'Door Track/Header',v('x_studio_30_door_trackheader_')],[31,'Door Limit Switches Status',v('x_studio_31_door_limit_switches_status_')],[32,'Car Fan & Light Status',v('x_studio_32_car_fan_light_status_')],[33,'Rope & Tension Status',v('x_studio_33_rope_tension_status_')],[34,'Leveling & Proximities Switches',v('x_studio_34_leveling_proximities_switches_')],[35,'Leveling/Shelter Plates Status',v('x_studio_35_levelingshelter_plates_status_')],[36,'Alarm Bell Button',v('x_studio_36_alarm_bell_button_')],[37,'Alarm & Intercom',v('x_studio_37_alarm_intercom_')],[38,'Car Call Push Buttons',v('x_studio_38_car_call_push_buttons_')]];
    final pit = [[39,'Pit Clean',v('x_studio_39_pit_clean_')],[40,'PIT Light',v('x_studio_40_pit_light_')],[41,'PIT Stop Switch',v('x_studio_41_pit_stop_switch_')],[42,'Governor Tension',v('x_studio_42_governor_tension_')],[43,'Buffer & Buffer Switches',v('x_studio_43_buffer_buffer_switches_')],[44,'PIT Ladder Status',v('x_studio_44_pit_ladder_status_')]];

    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(10 * PdfPageFormat.mm),
      build: (ctx) => [
        _header(logo),
        pw.Table(border: pw.TableBorder.all(width: 0.5),
          columnWidths: const {0: pw.FlexColumnWidth(), 1: pw.FlexColumnWidth()},
          children: [
            _mrow('Project Co No: ${s("x_studio_project_co_no")}', 'Brand Name: ${s("x_studio_brand_name")}'),
            _mrow('TIME IN: ${s("x_studio_time_in")}', 'TIME OUT: ${s("x_studio_time_out")}'),
            _mrow('Technical Name: ${s("x_studio_technical_name")}', 'Date: ${s("x_studio_date_of_work_acomplishment")}'),
            _mrow('Control Type: ${s("x_studio_control_type")}', 'Floors: ${s("x_studio_no_of_floors_opening")}'),
          ]),
        _sec('Machine Room Check Point MRA/MRL'), _cbTable(mr),
        _sec('Shaft Inside & Car Inside Check Point'), _cbTable(sh),
        _sec('PIT Area Check Point'), _cbTable(pit),
        pw.Container(decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.5)),
          padding: const pw.EdgeInsets.all(4),
          constraints: const pw.BoxConstraints(minHeight: 25),
          child: pw.Text('Remarks:', style: const pw.TextStyle(fontSize: 7))),
        pw.Table(border: pw.TableBorder.all(width: 0.5),
          columnWidths: const {0: pw.FlexColumnWidth(), 1: pw.FlexColumnWidth(), 2: pw.FlexColumnWidth()},
          children: [pw.TableRow(children: [
            _sigCell('Technician', s('x_studio_technical_name')),
            _sigCell('Client', clientName),
            _sigCell('Checked by', ''),
          ])]),
      ],
    ));
    return pdf.save();
  }
}
