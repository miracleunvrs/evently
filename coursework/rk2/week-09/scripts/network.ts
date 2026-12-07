import { Connection } from "@solana/web3.js";
export const DEVNET_GENESIS = "EtWTRABZaYq6iMfeYKouRu166VU2xqa1wcaWoxPkrZBG";
export async function assertDevnetOrLocal(connection: Connection): Promise<void> {
  const url = new URL(connection.rpcEndpoint);
  if (["127.0.0.1", "localhost", "[::1]"].includes(url.hostname)) return;
  if (await connection.getGenesisHash() !== DEVNET_GENESIS) throw new Error("Evently coursework requires devnet or localhost");
}
