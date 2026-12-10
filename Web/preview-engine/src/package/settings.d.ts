import type { WidgetManifest, WidgetSetting } from "../types.js";

export type SettingValue = boolean | number | string | null | { name: string; latitude: number; longitude: number };
export const settingsStorageKey: "settings.v1";
export const settingsRuntimeVersion: string;
export const settingTypes: WidgetSetting["type"][];
export const settingsLimits: Record<string, number>;
export function decodeSettings(value: unknown): string | null;
export function validateSettings(manifest: WidgetManifest, error: (code: string, message: string) => void, supportsRuntime: (minimum: string, current?: string) => boolean): void;
export function settingDefault(setting: WidgetSetting): SettingValue;
export function validSettingValue(setting: WidgetSetting, value: unknown): boolean;
export function resolveSettings(declarations: WidgetSetting[] | null | undefined, saved: unknown): Record<string, SettingValue>;
export function settingsRecord(declarations: WidgetSetting[] | null | undefined, values: Record<string, unknown>): { formatVersion: 1; values: Record<string, SettingValue> };
