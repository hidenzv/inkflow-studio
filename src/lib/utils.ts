import { clsx, type ClassValue } from "clsx";
import { twMerge } from "tailwind-merge";

export function cn(...inputs: ClassValue[]) {
  return twMerge(clsx(inputs));
}

export function sanitizeText(value: string = ""): string {
  return value.trim().replace(/\s+/g, " ");
}

export function isValidEmail(email: string = ""): boolean {
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email.trim());
}

export function normalizePhoneBR(phone: string = ""): string {
  return phone.replace(/\D/g, "").slice(0, 11);
}