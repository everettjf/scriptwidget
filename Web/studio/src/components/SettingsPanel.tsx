import { useState, type ReactNode } from "react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { isObject, parseMocks } from "@/mockData.ts";
import { resolveSettings, settingsRecord, settingsStorageKey, type SettingValue } from "../../../preview-engine/src/package/settings.js";
import type { WidgetSetting } from "../../../preview-engine/src/types.js";

// Settings 1.0 in the browser: the same form the apps draw, saved into the
// preview's mock storage under settings.v1 so $settings reads it.
export function SettingsPanel({ settings, fixtures, onFixtures }: { settings: WidgetSetting[]; fixtures: string; onFixtures(text: string): void }) {
  const [error, setError] = useState("");
  let data: Record<string, unknown> = {};
  try { data = parseMocks(fixtures); } catch { data = {}; }
  const storage = isObject(data.storage) ? data.storage : {};
  const values = resolveSettings(settings, storage[settingsStorageKey]);

  const write = (next: Record<string, SettingValue> | null) => {
    try {
      const current = parseMocks(fixtures);
      const nextStorage = { ...(isObject(current.storage) ? current.storage : {}) };
      if (next === null) delete nextStorage[settingsStorageKey];
      else nextStorage[settingsStorageKey] = settingsRecord(settings, next);
      onFixtures(JSON.stringify({ ...current, storage: nextStorage }, null, 2));
      setError("");
    } catch (reason) { setError((reason as Error).message); }
  };
  const change = (key: string, value: SettingValue) => write({ ...values, [key]: value });

  return (
    <section aria-label="Widget settings" className="grid gap-2 rounded-md border p-2">
      <div className="flex items-center justify-between gap-2">
        <h3 className="text-xs font-medium">Widget settings</h3>
        <Button variant="ghost" size="sm" className="h-7 text-xs" onClick={() => write(null)}>Reset to defaults</Button>
      </div>
      {settings.map((setting) => <SettingField key={setting.key} setting={setting} value={values[setting.key] ?? null} onChange={(value) => change(setting.key, value)} />)}
      <p className="text-xs text-muted-foreground">The form the app shows for this widget. Values are kept in the preview's mock storage under {settingsStorageKey}; scripts read them from $settings.</p>
      {error && <p role="alert" className="text-xs text-destructive">{error}</p>}
    </section>
  );
}

function SettingField({ setting, value, onChange }: { setting: WidgetSetting; value: SettingValue; onChange(value: SettingValue): void }) {
  const id = `setting-${setting.key}`;
  const row = (control: ReactNode) => (
    <div className="grid grid-cols-[minmax(0,1fr)_minmax(0,1.3fr)] items-center gap-2">
      <Label htmlFor={id} className="text-xs font-normal">{setting.title}</Label>
      {control}
    </div>
  );
  const select = "h-8 min-w-0 rounded-md border bg-background px-2 text-xs";
  switch (setting.type) {
    case "toggle":
      return row(<input id={id} type="checkbox" className="h-4 w-4 justify-self-start" checked={value === true} onChange={(event) => onChange(event.target.checked)} />);
    case "choice":
      return row(<select id={id} className={select} value={String(value ?? "")} onChange={(event) => onChange(event.target.value)}>
        {(setting.options ?? []).map((option) => <option key={option.value} value={option.value}>{option.title}</option>)}
      </select>);
    case "text":
      return row(<Input id={id} className="h-8 text-xs" maxLength={setting.maxLength ?? 100} placeholder={setting.placeholder ?? undefined} value={typeof value === "string" ? value : ""} onChange={(event) => onChange(event.target.value)} />);
    case "number":
      return row(<Input id={id} type="number" className="h-8 text-xs" min={setting.min ?? undefined} max={setting.max ?? undefined} step={setting.step ?? "any"} value={typeof value === "number" ? value : ""}
        onChange={(event) => { if (event.target.value !== "" && Number.isFinite(event.target.valueAsNumber)) onChange(Math.min(Math.max(event.target.valueAsNumber, setting.min ?? -Infinity), setting.max ?? Infinity)); }} />);
    case "date":
      return row(<Input id={id} type="date" className="h-8 text-xs" min="1900-01-01" max="2200-12-31" value={typeof value === "string" ? value : ""} onChange={(event) => onChange(event.target.value || null)} />);
    case "color":
      return row(<input id={id} type="color" className="h-8 w-16" value={typeof value === "string" ? value.toLowerCase() : "#0a84ff"} onChange={(event) => onChange(event.target.value.toUpperCase())} />);
    case "place": {
      const place = isObject(value) ? value as { name: string; latitude: number; longitude: number } : null;
      return <PlaceField id={id} title={setting.title} place={place} onChange={onChange} />;
    }
    case "calendar":
      return row(<Input id={id} className="h-8 text-xs" placeholder="Calendar ID" value={typeof value === "string" ? value : ""} onChange={(event) => onChange(event.target.value || null)} />);
    default:
      return null;
  }
}

// The apps search Apple Maps; the browser preview takes a name and coordinates.
function PlaceField({ id, title, place, onChange }: { id: string; title: string; place: { name: string; latitude: number; longitude: number } | null; onChange(value: SettingValue): void }) {
  const [name, setName] = useState(place?.name ?? "");
  const [latitude, setLatitude] = useState(place ? String(place.latitude) : "");
  const [longitude, setLongitude] = useState(place ? String(place.longitude) : "");
  const apply = () => {
    const lat = Number(latitude), lon = Number(longitude);
    if (name.trim() && latitude !== "" && longitude !== "" && Number.isFinite(lat) && Number.isFinite(lon)) onChange({ name: name.trim(), latitude: lat, longitude: lon });
  };
  return (
    <fieldset className="grid gap-1">
      <legend className="text-xs">{title}{place ? ` · ${place.name}` : " · not chosen"}</legend>
      <div className="grid grid-cols-3 gap-1">
        <Input id={id} aria-label={`${title} name`} className="h-8 text-xs" placeholder="City" value={name} onChange={(event) => setName(event.target.value)} onBlur={apply} />
        <Input aria-label={`${title} latitude`} type="number" step="any" className="h-8 text-xs" placeholder="Latitude" value={latitude} onChange={(event) => setLatitude(event.target.value)} onBlur={apply} />
        <Input aria-label={`${title} longitude`} type="number" step="any" className="h-8 text-xs" placeholder="Longitude" value={longitude} onChange={(event) => setLongitude(event.target.value)} onBlur={apply} />
      </div>
    </fieldset>
  );
}
