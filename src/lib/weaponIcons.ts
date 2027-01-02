export interface WeaponIconTemplate {
  presetId: string;
  name: string;
  aspect: number;
  /** 36x14 row-major 1-bit silhouette (504 bits encoded as 126 hex chars) */
  hex: string;
}

export const WEAPON_ICON_W = 36;
export const WEAPON_ICON_H = 14;

/**
 * Exact CS2 weapon silhouettes extracted from the user's CT & T buy menu images.
 * Used to match the highlighted (in-hand) weapon icon in the bottom-right HUD.
 */
export const WEAPON_ICON_TEMPLATES: WeaponIconTemplate[] = [
  { presetId: 'preset_bizon', name: 'PP-Bizon', aspect: 3.353, hex: '000007c040003ffffc0007ffffc000fffffffffffffffffffffffe807fffffe81c7dfffe87839fffefc0700000e00700000000700000000e00000000600000' },
  { presetId: 'preset_p90', name: 'P90', aspect: 2.688, hex: '0000040e000000ffe000000fff0001fffff8ffffffff8ffffffff8fffffffffffffffff8fffe3f7f8fffe3f3f8fffe3fbb0fffffff80fffff9f00ff0ff1e00' },
  { presetId: 'preset_mp7', name: 'MP7', aspect: 1.632, hex: '1ffffffe0ffffffff0ffffffff8fffffffffffffffff0e01fd03c0c01f803c0801f803c0001f803c0001f80180001f80000000f80000000f80000000f80000' },
  { presetId: 'preset_ak47', name: 'AK-47', aspect: 3.593, hex: '003ffffe0003ffffe30fffffffffffffffe0ffffe0000ff39e0000fc31e0000f070e0000c060f000000607800000007800000003c000000018000000018000' },
  { presetId: 'preset_famas', name: 'FAMAS', aspect: 2.882, hex: '000ffff807bfc001c0fffc00180fffffff80fffffffc0fffffff80fffffff00fff3f0000fcf3f000000e38000000e70000000e70000000e20000000e000000' },
  { presetId: 'preset_m4a1s', name: 'M4A1-S', aspect: 4.067, hex: '001c0000000307c000ffffff03ffffffffffffffffffff87f3c000f03f00000c0370000000370000000730000000630000000e30000000e380000004300000' },
  { presetId: 'preset_galil', name: 'Galil AR', aspect: 3.846, hex: '003ffff80007ffffeffffffffff9fffff8809e7f98000a03f80000e03380000c021800000061c00000061c00000001c00000001c00000001c0000000080000' },
  { presetId: 'preset_deagle', name: 'Desert Eagle', aspect: 1.778, hex: '07fffffff1ffffffff3ffffffff3fffffffeffffffffcfffce00000ffcc00000ff8400001ff0000001ff0000001ff0000003fe0000003fe0000003fe000000' },
  { presetId: 'preset_m4a4', name: 'M4A4', aspect: 3.333, hex: '0001000007f87ffff0ffffffffffffffffffff8ffffc0ff07fc000fe07fc000f8073c000e0073c000c00e3c000800e3c000000c3c000000c3c00000001c000' },
  { presetId: 'preset_aug', name: 'AUG', aspect: 2.400, hex: '0003f80000003f00000001f00007ffffffffffffffc00ffffff000fff1f9800fcf301800f87201800707200800007000000007000000007800000003000000' },
  { presetId: 'preset_sg553', name: 'SG 553', aspect: 3.333, hex: '001f00040003f8006000fffffe0ffffffffffffffffe7fffffffc0fe7fc0000f07780000c0e380000c1e38000000c3800000003c00000001c00000001c0000' },
  { presetId: 'preset_m249', name: 'M249', aspect: 3.000, hex: '000000e00000000700000180100000ffffe0f07fffffffffffffffffffffffffffffffe0fe01fff00f8018f00080038f00000030f00000010f00000000f000' },
  { presetId: 'preset_ump45', name: 'UMP-45', aspect: 2.789, hex: '00010000c0003ff80c000fffffeffffffffffffffffffc7ffffffcc7c1ffc30cf01ffc30f801f7c304001d8e30000380e30000380e10000100e00000000600' },
  { presetId: 'preset_mac10', name: 'MAC-10', aspect: 1.633, hex: 'fffffffffffffffffcffffffff8f81ffff00f00ff0c00000ffe000000ff0000000ff0000000ff0000000ff00000003e00000003e00000003e00000003e0000' },
  { presetId: 'preset_tec9', name: 'Tec-9', aspect: 1.839, hex: '7fffffffeffffffffffffffffffffffffffc7fffff0001ffdfe0001feffc0003ffffc0007f83fc000ff00fc000fe00fc000fe00fc000fe00fc0000000fc000' },
  { presetId: 'preset_mp9', name: 'MP9', aspect: 2.474, hex: '0007ffff0000fffff0000fffffffffffffff801ffffff800fffffc80003e3f680003fc7000003e07000007c07000007c07000007c07800007c07800007c030' },
  { presetId: 'preset_glock', name: 'Glock-18', aspect: 1.579, hex: '0ffffffff1ffffffff1ffffffff1ffffffff07fffffff07ffc380007ffc38000ffe180001ffc000003ff8000007ff000000fff000000ffe0000003fe000000' },
  { presetId: 'preset_usps', name: 'USP-S', aspect: 2.750, hex: '3ffffffff7ffffffff7ffffffffffffcfffeffffc00007ff8000003e00000007e00000007c00000007c0000000fc0000000fc0000000fc0000000f80000000' },
  { presetId: 'preset_cz75a', name: 'CZ75-Auto', aspect: 1.579, hex: '1ffffffff1ffffffff1ffffff801fffff8001ffe7f0001ff00f0001ff00f8003fc00fc003f8007c007f8007c00ff8007e00ff8003e003f0003f00000003e00' },
  { presetId: 'preset_dualies', name: 'Dual Berettas', aspect: 2.933, hex: '3fffc7fff7fffcffff7fffcffff7fff9ffff3ff00ffec3e600f8003fe00ff007fc01ff007c001f000fc001f000f8003f000f8003f000f8001f00038000e000' },
  { presetId: 'preset_p250', name: 'P250', aspect: 1.333, hex: '3ffffffff7ffffffff7ffffffff7ffffffff3ffffffff1fff008001ffe000001fff000003ffc000007ff800000fff000000fff000000ffe000000ffe000000' },
  { presetId: 'preset_fiveseven', name: 'Five-SeveN', aspect: 1.412, hex: 'fffffffffffffffffffffffffffffffffffffffffe0001ff0060001ffffc0003ffff80007ff0000007fe000000ffe000000ffe000000ffc000000ff8000000' },
];
