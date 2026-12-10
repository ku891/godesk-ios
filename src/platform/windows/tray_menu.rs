//! Floating card style tray context menu drawn with Win32 owner-draw items.
//!
//! The tray-icon crate can only attach a native menu on Windows, which renders
//! with system colors and cannot carry icons or a red danger item. This module
//! builds an `MF_OWNERDRAW` popup menu and paints each row itself so the tray
//! menu matches the in-app design.

use crate::client::translate;
use hbb_common::log;
use std::{
    cell::RefCell,
    mem::size_of,
    ptr,
    sync::OnceLock,
};
use winapi::{
    shared::{
        minwindef::{DWORD, LPARAM, LRESULT, TRUE, UINT, WPARAM},
        windef::{HBRUSH, HGDIOBJ, HFONT, HWND, RECT},
    },
    um::{
        libloaderapi::GetModuleHandleW,
        wingdi::{
            CreateFontW, CreateSolidBrush, DeleteObject, GetDeviceCaps, GetStockObject, RoundRect,
            SelectObject, SetBkMode, SetTextColor, CLIP_DEFAULT_PRECIS, CLEARTYPE_QUALITY,
            DEFAULT_CHARSET, DEFAULT_PITCH, FF_DONTCARE, FW_NORMAL, LOGPIXELSY, NULL_PEN,
            OUT_DEFAULT_PRECIS, TRANSPARENT,
        },
        winuser::{
            AppendMenuW, CreatePopupMenu, CreateWindowExW, DefWindowProcW, DestroyMenu,
            DestroyWindow, DrawTextW, FillRect, GetDC, PostMessageW, RegisterClassW, ReleaseDC,
            SetForegroundWindow, SetMenuInfo, TrackPopupMenuEx, DRAWITEMSTRUCT, MEASUREITEMSTRUCT,
            MENUINFO, MF_OWNERDRAW, MIM_BACKGROUND, ODS_SELECTED, ODT_MENU, TPM_BOTTOMALIGN,
            TPM_LEFTALIGN, TPM_RETURNCMD, TPM_RIGHTBUTTON, WM_DRAWITEM, WM_MEASUREITEM, WM_NULL,
            WNDCLASSW, DT_END_ELLIPSIS, DT_LEFT, DT_NOPREFIX, DT_RIGHT, DT_SINGLELINE, DT_VCENTER,
        },
    },
};

pub const ITEM_OPEN: u32 = 1;
pub const ITEM_SETTINGS: u32 = 2;
pub const ITEM_CHECK_UPDATES: u32 = 3;
pub const ITEM_STOP_SERVICE: u32 = 4;
pub const ITEM_EXIT: u32 = 5;
const ITEM_SEPARATOR: u32 = 0xE000;

// COLORREF is 0x00BBGGRR, so these read in reverse of the RGB hex in comments.
const WHITE: u32 = 0x00FF_FFFF;
const TEXT: u32 = 0x0029_231F; // #1F2329
const ICON: u32 = 0x0043_403C; // #3C4043
const SUB: u32 = 0x0099_908A; // #8A9099
const DANGER: u32 = 0x0025_30D9; // #D93025
const HOVER: u32 = 0x00FC_F3EE; // #EEF3FC
const SEPARATOR: u32 = 0x00F1_EEEC; // #ECEEF1

struct Entry {
    id: u32,
    label: Vec<u16>,
    glyph: Vec<u16>,
    trailing: Option<Vec<u16>>,
    danger: bool,
    separator: bool,
}

impl Entry {
    fn new(id: u32, label: String, glyph: &str) -> Self {
        Self {
            id,
            label: wide(&label),
            glyph: wide(glyph),
            trailing: None,
            danger: false,
            separator: false,
        }
    }

    fn separator() -> Self {
        Self {
            id: ITEM_SEPARATOR,
            label: Vec::new(),
            glyph: Vec::new(),
            trailing: None,
            danger: false,
            separator: true,
        }
    }
}

struct MenuState {
    entries: Vec<Entry>,
    width: u32,
    row_height: u32,
    sep_height: u32,
    icon_x: u32,
    text_x: u32,
    right_pad: u32,
    radius: u32,
    hover_inset_h: u32,
    hover_inset_v: u32,
    sep_pad: u32,
    text_font: HFONT,
    sub_font: HFONT,
    icon_font: HFONT,
    white_brush: HBRUSH,
    hover_brush: HBRUSH,
    sep_brush: HBRUSH,
}

impl Drop for MenuState {
    fn drop(&mut self) {
        unsafe {
            for handle in [
                self.text_font as HGDIOBJ,
                self.sub_font as HGDIOBJ,
                self.icon_font as HGDIOBJ,
                self.white_brush as HGDIOBJ,
                self.hover_brush as HGDIOBJ,
                self.sep_brush as HGDIOBJ,
            ] {
                if !handle.is_null() {
                    DeleteObject(handle);
                }
            }
        }
    }
}

impl MenuState {
    fn new(entries: Vec<Entry>, scale: f32) -> Self {
        let s = |v: f32| ((v * scale).round() as u32).max(1);
        unsafe {
            Self {
                entries,
                width: s(248.0),
                row_height: s(38.0),
                sep_height: s(9.0),
                icon_x: s(18.0),
                text_x: s(48.0),
                right_pad: s(16.0),
                radius: s(6.0),
                hover_inset_h: s(6.0),
                hover_inset_v: s(2.0),
                sep_pad: s(14.0),
                text_font: create_font(s(13.5), "Segoe UI"),
                sub_font: create_font(s(12.0), "Segoe UI"),
                icon_font: create_font(s(15.0), "Segoe MDL2 Assets"),
                white_brush: CreateSolidBrush(WHITE),
                hover_brush: CreateSolidBrush(HOVER),
                sep_brush: CreateSolidBrush(SEPARATOR),
            }
        }
    }

    fn entry(&self, id: u32) -> Option<&Entry> {
        self.entries.iter().find(|entry| entry.id == id)
    }

    fn entry_height(&self, id: u32) -> u32 {
        match self.entry(id) {
            Some(entry) if entry.separator => self.sep_height,
            _ => self.row_height,
        }
    }

    unsafe fn draw(&self, item: &mut DRAWITEMSTRUCT) {
        let hdc = item.hDC;
        FillRect(hdc, &item.rcItem, self.white_brush);
        let Some(entry) = self.entry(item.itemID) else {
            return;
        };
        let rc = item.rcItem;
        if entry.separator {
            let y = rc.top + (rc.bottom - rc.top) / 2;
            let line = RECT {
                left: rc.left + self.sep_pad as i32,
                top: y,
                right: rc.right - self.sep_pad as i32,
                bottom: y + 1,
            };
            FillRect(hdc, &line, self.sep_brush);
            return;
        }
        if item.itemState & ODS_SELECTED != 0 {
            let inset_h = self.hover_inset_h as i32;
            let inset_v = self.hover_inset_v as i32;
            let hover = RECT {
                left: rc.left + inset_h,
                top: rc.top + inset_v,
                right: rc.right - inset_h,
                bottom: rc.bottom - inset_v,
            };
            let old_brush = SelectObject(hdc, self.hover_brush as HGDIOBJ);
            let old_pen = SelectObject(hdc, GetStockObject(NULL_PEN as i32) as HGDIOBJ);
            let radius = (self.radius * 2) as i32;
            RoundRect(hdc, hover.left, hover.top, hover.right, hover.bottom, radius, radius);
            SelectObject(hdc, old_pen);
            SelectObject(hdc, old_brush);
        }
        let color = if entry.danger { DANGER } else { ICON };
        SetBkMode(hdc, TRANSPARENT as i32);
        SelectObject(hdc, self.icon_font as HGDIOBJ);
        SetTextColor(hdc, color);
        let mut icon_rc = RECT {
            left: rc.left + self.icon_x as i32,
            top: rc.top,
            right: rc.left + self.text_x as i32,
            bottom: rc.bottom,
        };
        DrawTextW(
            hdc,
            entry.glyph.as_ptr(),
            entry.glyph.len() as i32 - 1,
            &mut icon_rc,
            DT_LEFT | DT_VCENTER | DT_SINGLELINE | DT_NOPREFIX,
        );
        SetTextColor(hdc, if entry.danger { DANGER } else { TEXT });
        SelectObject(hdc, self.text_font as HGDIOBJ);
        let mut text_rc = RECT {
            left: rc.left + self.text_x as i32,
            top: rc.top,
            right: rc.right - self.right_pad as i32,
            bottom: rc.bottom,
        };
        DrawTextW(
            hdc,
            entry.label.as_ptr(),
            entry.label.len() as i32 - 1,
            &mut text_rc,
            DT_LEFT | DT_VCENTER | DT_SINGLELINE | DT_NOPREFIX | DT_END_ELLIPSIS,
        );
        if let Some(trailing) = &entry.trailing {
            SetTextColor(hdc, SUB);
            SelectObject(hdc, self.sub_font as HGDIOBJ);
            DrawTextW(
                hdc,
                trailing.as_ptr(),
                trailing.len() as i32 - 1,
                &mut text_rc,
                DT_RIGHT | DT_VCENTER | DT_SINGLELINE | DT_NOPREFIX,
            );
        }
    }
}

thread_local! {
    static MENU_STATE: RefCell<Option<MenuState>> = RefCell::new(None);
}

/// Shows the popup menu at the given physical screen position and blocks until
/// the menu closes. Returns the chosen item id, or `None` when dismissed.
pub fn show(with_stop_service: bool, x: i32, y: i32) -> Option<u32> {
    unsafe {
        if !ensure_class_registered() {
            log::error!("Failed to register the tray menu window class");
            return None;
        }
        let menu = CreatePopupMenu();
        if menu.is_null() {
            return None;
        }
        let state = MenuState::new(build_entries(with_stop_service), dpi_scale());
        for entry in &state.entries {
            AppendMenuW(menu, MF_OWNERDRAW, entry.id as usize, ptr::null());
        }
        let info = MENUINFO {
            cbSize: size_of::<MENUINFO>() as DWORD,
            fMask: MIM_BACKGROUND,
            dwStyle: 0,
            cyMax: 0,
            hbrBack: state.white_brush,
            dwContextHelpID: 0,
            dwMenuData: 0,
        };
        SetMenuInfo(menu, &info);
        let class = wide(OWNER_CLASS);
        let hwnd = CreateWindowExW(
            0,
            class.as_ptr(),
            class.as_ptr(),
            0,
            0,
            0,
            0,
            0,
            ptr::null_mut(),
            ptr::null_mut(),
            GetModuleHandleW(ptr::null()),
            ptr::null_mut(),
        );
        if hwnd.is_null() {
            DestroyMenu(menu);
            return None;
        }
        MENU_STATE.with(|cell| *cell.borrow_mut() = Some(state));
        // The owner window must be foreground, otherwise the menu does not
        // close when the user clicks somewhere else.
        SetForegroundWindow(hwnd);
        let cmd = TrackPopupMenuEx(
            menu,
            TPM_RETURNCMD | TPM_RIGHTBUTTON | TPM_LEFTALIGN | TPM_BOTTOMALIGN,
            x,
            y,
            hwnd,
            ptr::null_mut(),
        );
        PostMessageW(hwnd, WM_NULL, 0, 0);
        DestroyWindow(hwnd);
        DestroyMenu(menu);
        MENU_STATE.with(|cell| cell.borrow_mut().take());
        if cmd > 0 {
            Some(cmd as u32)
        } else {
            None
        }
    }
}

const OWNER_CLASS: &str = "GoDeskTrayMenuOwner";

fn ensure_class_registered() -> bool {
    static REGISTERED: OnceLock<bool> = OnceLock::new();
    *REGISTERED.get_or_init(|| unsafe {
        let class = wide(OWNER_CLASS);
        let wc = WNDCLASSW {
            style: 0,
            lpfnWndProc: Some(owner_wnd_proc),
            cbClsExtra: 0,
            cbWndExtra: 0,
            hInstance: GetModuleHandleW(ptr::null()),
            hIcon: ptr::null_mut(),
            hCursor: ptr::null_mut(),
            hbrBackground: ptr::null_mut(),
            lpszMenuName: ptr::null(),
            lpszClassName: class.as_ptr(),
        };
        RegisterClassW(&wc) != 0
    })
}

unsafe extern "system" fn owner_wnd_proc(
    hwnd: HWND,
    msg: UINT,
    wparam: WPARAM,
    lparam: LPARAM,
) -> LRESULT {
    match msg {
        WM_MEASUREITEM => {
            let item = lparam as *mut MEASUREITEMSTRUCT;
            if !item.is_null() && (*item).CtlType == ODT_MENU {
                let handled = MENU_STATE.with(|cell| match cell.borrow().as_ref() {
                    Some(state) => {
                        (*item).itemWidth = state.width;
                        (*item).itemHeight = state.entry_height((*item).itemID);
                        true
                    }
                    None => false,
                });
                if handled {
                    return TRUE as LRESULT;
                }
            }
        }
        WM_DRAWITEM => {
            let item = lparam as *mut DRAWITEMSTRUCT;
            if !item.is_null() && (*item).CtlType == ODT_MENU {
                let handled = MENU_STATE.with(|cell| match cell.borrow().as_ref() {
                    Some(state) => {
                        state.draw(&mut *item);
                        true
                    }
                    None => false,
                });
                if handled {
                    return TRUE as LRESULT;
                }
            }
        }
        _ => {}
    }
    DefWindowProcW(hwnd, msg, wparam, lparam)
}

fn build_entries(with_stop_service: bool) -> Vec<Entry> {
    let mut entries = vec![
        Entry::new(ITEM_OPEN, translate("Open".to_owned()), "\u{E7F4}"),
        Entry::new(ITEM_SETTINGS, translate("Settings".to_owned()), "\u{E713}"),
    ];
    let mut updates = Entry::new(
        ITEM_CHECK_UPDATES,
        translate("Check for updates".to_owned()),
        "\u{E895}",
    );
    updates.trailing = Some(wide(&format!("v{}", crate::VERSION)));
    entries.push(updates);
    if with_stop_service {
        entries.push(Entry::new(
            ITEM_STOP_SERVICE,
            translate("Stop service".to_owned()),
            "\u{E71D}",
        ));
    }
    entries.push(Entry::separator());
    let mut exit = Entry::new(ITEM_EXIT, translate("Exit".to_owned()), "\u{E7E8}");
    exit.danger = true;
    entries.push(exit);
    entries
}

unsafe fn create_font(height: u32, face: &str) -> HFONT {
    let face = wide(face);
    CreateFontW(
        -(height as i32),
        0,
        0,
        0,
        FW_NORMAL,
        0,
        0,
        0,
        DEFAULT_CHARSET,
        OUT_DEFAULT_PRECIS,
        CLIP_DEFAULT_PRECIS,
        CLEARTYPE_QUALITY,
        DEFAULT_PITCH | FF_DONTCARE,
        face.as_ptr(),
    )
}

fn dpi_scale() -> f32 {
    unsafe {
        let dc = GetDC(ptr::null_mut());
        let dpi = if dc.is_null() {
            96
        } else {
            let dpi = GetDeviceCaps(dc, LOGPIXELSY);
            ReleaseDC(ptr::null_mut(), dc);
            dpi
        };
        (dpi.max(96) as f32) / 96.0
    }
}

fn wide(s: &str) -> Vec<u16> {
    super::wide_string(s)
}
