import type { StateValue } from "../../engine/runtime";
import { AdapterInputError, AdapterUpstreamError, type ServerSourceAdapter } from "./types";

function round2(n: number): number {
  return Math.round(n * 100) / 100;
}

function describeWeatherCode(code: number | undefined): string {
  switch (code ?? -1) {
    case 0: return "Clear";
    case 1:
    case 2: return "Partly Cloudy";
    case 3: return "Overcast";
    case 45:
    case 48: return "Foggy";
    case 51:
    case 53:
    case 55: return "Drizzle";
    case 61:
    case 63:
    case 65: return "Rain";
    case 71:
    case 73:
    case 75: return "Snow";
    case 80:
    case 81:
    case 82: return "Showers";
    case 95:
    case 96:
    case 99: return "Storms";
    default: return "Fair";
  }
}

function parseCoords(params: URLSearchParams): { lat: number; lon: number } | null {
  const latRaw = params.get("lat");
  const lonRaw = params.get("lon");
  if (latRaw === null && lonRaw === null) return null;
  if (latRaw === null || lonRaw === null) {
    throw new AdapterInputError("Provide both lat and lon, or use place=<city>.");
  }
  const lat = Number(latRaw);
  const lon = Number(lonRaw);
  if (!Number.isFinite(lat) || !Number.isFinite(lon) || lat < -90 || lat > 90 || lon < -180 || lon > 180) {
    throw new AdapterInputError("Invalid coordinates: lat must be -90..90 and lon must be -180..180.");
  }
  return { lat: round2(lat), lon: round2(lon) };
}

function parsePlace(params: URLSearchParams): string {
  const raw = (params.get("place") ?? "").trim();
  if (!raw || raw.toLowerCase() === "device") {
    throw new AdapterInputError("Provide ?place=<city> or ?lat=<lat>&lon=<lon>.");
  }
  if (raw.length > 80) {
    throw new AdapterInputError("Place name must be 80 characters or fewer.");
  }
  return raw;
}

type OpenMeteoGeoResponse = {
  results?: Array<{
    name?: string;
    country?: string;
    latitude?: number;
    longitude?: number;
  }>;
};

type OpenMeteoForecastResponse = {
  current?: {
    temperature_2m?: number;
    wind_speed_10m?: number;
    weather_code?: number;
  };
  hourly?: {
    time?: string[];
    temperature_2m?: Array<number | null>;
    precipitation_probability?: Array<number | null>;
    uv_index?: Array<number | null>;
  };
};

export const weatherAdapter: ServerSourceAdapter = {
  kind: "weather",
  cacheTtlSeconds: 900, // 15 minutes edge cache

  normalizeCacheKey(params: URLSearchParams): string {
    const coords = parseCoords(params);
    if (coords) {
      return `lat=${coords.lat.toFixed(2)}&lon=${coords.lon.toFixed(2)}`;
    }
    const place = parsePlace(params).toLowerCase();
    return `place=${encodeURIComponent(place)}`;
  },

  async fetchFields({ params, fetchImpl }) {
    const doFetch = fetchImpl ?? fetch;
    const coords = parseCoords(params);

    let lat: number;
    let lon: number;
    let resolvedPlace: string | undefined;

    if (coords) {
      lat = coords.lat;
      lon = coords.lon;
    } else {
      const place = parsePlace(params);
      const geoUrl = `https://geocoding-api.open-meteo.com/v1/search?name=${encodeURIComponent(place)}&count=1&language=en&format=json`;
      const geoResp = await doFetch(geoUrl, {
        headers: { Accept: "application/json" },
      });
      if (!geoResp.ok) {
        throw new AdapterUpstreamError(`Weather geocoding failed (${geoResp.status}).`);
      }
      const geoData = (await geoResp.json()) as OpenMeteoGeoResponse;
      const first = geoData.results?.[0];
      if (!first || typeof first.latitude !== "number" || typeof first.longitude !== "number") {
        throw new AdapterInputError(`Could not find location '${place}'.`, 404);
      }
      lat = round2(first.latitude);
      lon = round2(first.longitude);
      resolvedPlace = [first.name, first.country].filter(Boolean).join(", ");
    }

    const forecastUrl =
      `https://api.open-meteo.com/v1/forecast?latitude=${lat}&longitude=${lon}` +
      `&current=temperature_2m,weather_code,wind_speed_10m` +
      `&hourly=temperature_2m,precipitation_probability,uv_index` +
      `&daily=sunrise,sunset&timezone=auto`;

    const resp = await doFetch(forecastUrl, {
      headers: { Accept: "application/json" },
    });
    if (!resp.ok) {
      throw new AdapterUpstreamError(`Open-Meteo request failed (${resp.status}).`);
    }

    const r = (await resp.json()) as OpenMeteoForecastResponse;
    const tempCRaw = typeof r.current?.temperature_2m === "number" ? r.current.temperature_2m : null;
    const tempC = tempCRaw !== null ? Math.round(tempCRaw) : 0;
    const tempF = tempCRaw !== null ? Math.round(tempCRaw * 9 / 5 + 32) : 0;
    const windMph = typeof r.current?.wind_speed_10m === "number"
      ? Math.round(r.current.wind_speed_10m * 2.237)
      : 0;
    const condition = describeWeatherCode(r.current?.weather_code);
    const precipProb = typeof r.hourly?.precipitation_probability?.[0] === "number"
      ? Math.round(r.hourly.precipitation_probability[0]!)
      : 0;
    const uvRaw = typeof r.hourly?.uv_index?.[0] === "number" ? r.hourly.uv_index[0]! : 0;
    const uvIndex = Math.round(uvRaw * 10) / 10;

    const tempLabel = `${tempF}°F`;
    const tempCLabel = `${tempC}°C`;
    const windLabel = `${windMph} mph`;
    const precipLabel = `${precipProb}% rain`;

    const times = Array.isArray(r.hourly?.time) ? r.hourly!.time! : [];
    const probs = Array.isArray(r.hourly?.precipitation_probability) ? r.hourly!.precipitation_probability! : [];
    let bestHourLabel = condition;
    for (let i = 0; i < Math.min(times.length, probs.length); i++) {
      const p = probs[i] ?? 100;
      if (p <= 20 && typeof times[i] === "string") {
        bestHourLabel = `Best window: ${times[i].slice(-5)}`;
        break;
      }
    }

    const hourlyTemps = (r.hourly?.temperature_2m ?? [])
      .slice(0, 8)
      .filter((x): x is number => typeof x === "number" && Number.isFinite(x))
      .map((c) => Math.round(c * 9 / 5 + 32));
    const hourlyLabels = times.slice(0, 8).map((t) => (typeof t === "string" ? t.slice(-5, -3) : ""));

    const summaryParts = [tempLabel, condition, `Wind ${windLabel}`];
    if (resolvedPlace) summaryParts.unshift(resolvedPlace.split(",")[0]);
    const summaryLine = summaryParts.join(" · ");

    const fields: Record<string, StateValue> = {
      tempC,
      tempF,
      windMph,
      precipProb,
      uvIndex,
      condition,
      tempLabel,
      tempCLabel,
      windLabel,
      precipLabel,
      summaryLine,
      bestHourLabel,
      hourlyTemps,
      hourlyLabels,
      headline: bestHourLabel,
      kicker: summaryLine,
    };

    return {
      fields,
      meta: {
        provider: "open-meteo",
        latitude: lat,
        longitude: lon,
        ...(resolvedPlace ? { place: resolvedPlace } : {}),
      },
    };
  },
};
