import { PublicKey } from "@solana/web3.js";
import defaults from "./vault-config.example.json";
import idl from "./idl/evently_treasury.json";
// setup-demo writes an ignored local config. Without it the site renders setup instructions.
const local = import.meta.glob<{default: typeof defaults}>("./vault-config.json", {eager:true});
const cfg = local["./vault-config.json"]?.default ?? defaults;
export const CONFIGURED = cfg.initialized === true && cfg.programId === idl.address;
export const RPC_URL: string = import.meta.env.VITE_RPC_URL || cfg.rpcUrl;
export const PROGRAM_ID = new PublicKey(idl.address);
export const TOKEN_MINT = new PublicKey(cfg.tokenMint);
export const TOKEN_SYMBOL: string = cfg.tokenSymbol;
export const EXPLORER = (kind: "tx" | "address", id: string) =>
  `https://explorer.solana.com/${kind}/${id}?cluster=devnet`;
