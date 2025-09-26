import { Garden } from '@gardenfi/core';
import { Environment, DigestKey } from '@gardenfi/utils';
import { SupportedAssets } from '@gardenfi/orderbook';
import { createWalletClient, http } from 'viem';
import { privateKeyToAccount } from 'viem/accounts';
import winston from 'winston';

const logger = winston.createLogger({
    level: 'info',
    format: winston.format.combine(
        winston.format.timestamp(),
        winston.format.json()
    ),
    transports: [
        new winston.transports.Console({
            format: winston.format.combine(
                winston.format.colorize(),
                winston.format.simple()
            )
        })
    ]
});

export class GardenBridgeService {
    constructor(digestKey, citreaPrivateKey, citreaRpcUrl) {
        this.digestKey = digestKey;
        this.citreaPrivateKey = citreaPrivateKey;
        this.citreaRpcUrl = citreaRpcUrl;
        this.garden = null;
        this.activeOrders = new Map();
    }

    async initialize() {
        logger.info('Initializing Garden Bridge Service...');

        try {
            // Create digest key for Garden SDK
            const digestKeyObj = DigestKey.from(this.digestKey);

            // Set up Citrea wallet
            const citreaAccount = privateKeyToAccount(this.citreaPrivateKey);
            const citreaWalletClient = createWalletClient({
                account: citreaAccount,
                chain: {
                    id: 5115, // Citrea testnet chain ID
                    name: 'Citrea Testnet',
                    network: 'citrea-testnet',
                    nativeCurrency: { name: 'Citrea BTC', symbol: 'cBTC', decimals: 18 },
                    rpcUrls: {
                        default: { http: [this.citreaRpcUrl] },
                        public: { http: [this.citreaRpcUrl] }
                    }
                },
                transport: http(this.citreaRpcUrl)
            });

            // Initialize Garden SDK
            this.garden = Garden.fromWallets({
                environment: Environment.TESTNET,
                digestKey: digestKeyObj.val,
                wallets: {
                    evm: citreaWalletClient, // Citrea is EVM-compatible
                }
            });

            // Start order monitoring
            this.startOrderMonitoring();

            logger.info('Garden Bridge Service initialized successfully');

        } catch (error) {
            logger.error('Failed to initialize Garden Bridge Service:', error);
            throw error;
        }
    }

    /**
     * Create a Bitcoin → Citrea bridge order
     */
    async createBridgeOrder(commitment, recipientAddress, amount = '1000') {
        logger.info(`Creating bridge order for ${amount} sats to ${recipientAddress}`);

        try {
            // Define assets for Bitcoin testnet → Citrea cBTC
            const fromAsset = SupportedAssets.testnet.bitcoin_testnet_BTC;
            const toAsset = SupportedAssets.testnet.citrea_testnet_cBTC; // Assuming this exists

            // Construct order pair
            const orderPair = this.constructOrderPair(fromAsset, toAsset);

            // Get quote from Garden
            const quoteResult = await this.garden.quote.getQuote(
                orderPair,
                Number(amount),
                false // Specify input amount, not output
            );

            if (!quoteResult.ok) {
                throw new Error(`Quote failed: ${quoteResult.error}`);
            }

            // Choose first available quote
            const [strategyId, quoteAmount] = Object.entries(quoteResult.val.quotes)[0];

            // Create swap parameters
            const swapParams = {
                fromAsset,
                toAsset,
                sendAmount: amount,
                receiveAmount: quoteAmount,
                additionalData: {
                    strategyId,
                    // For Bitcoin swaps, we need to specify where user sends Bitcoin
                    btcAddress: undefined, // Garden will provide deposit address
                },
            };

            // Create the swap order
            const swapResult = await this.garden.swap(swapParams);

            if (!swapResult.ok) {
                throw new Error(`Swap creation failed: ${swapResult.error}`);
            }

            const order = swapResult.val;
            const depositAddress = order.source_swap.swap_id; // Bitcoin address for user to send to

            // Create our bridge order record
            const bridgeOrder = {
                orderId: order.create_order.create_id,
                depositAddress,
                fromAmount: amount,
                toAmount: quoteAmount,
                status: 'created',
                userCommitment: commitment,
                recipientAddress,
                createdAt: Date.now()
            };

            // Store order for monitoring
            this.activeOrders.set(bridgeOrder.orderId, bridgeOrder);

            logger.info(`Bridge order created: ${bridgeOrder.orderId}`);
            logger.info(`User should send ${amount} sats to: ${depositAddress}`);

            return bridgeOrder;

        } catch (error) {
            logger.error('Failed to create bridge order:', error);
            throw error;
        }
    }

    /**
     * Get status of a bridge order
     */
    getBridgeOrder(orderId) {
        return this.activeOrders.get(orderId);
    }

    /**
     * Get all active orders
     */
    getActiveOrders() {
        return Array.from(this.activeOrders.values());
    }

    /**
     * Start monitoring Garden orders and update statuses
     */
    startOrderMonitoring() {
        logger.info('Starting Garden order monitoring...');

        // Garden SDK event handlers
        this.garden.on('error', (order, error) => {
            logger.error(`Garden order error ${order.create_order?.create_id}:`, error);
            this.updateOrderStatus(order.create_order?.create_id, 'failed');
        });

        this.garden.on('success', (order, action, txHash) => {
            logger.info(`Garden order success: ${order} ${action} ${txHash}`);
            this.updateOrderStatus(order.create_order?.create_id, 'completed');
        });

        // Start Garden execution loop
        this.garden.execute().catch(error => {
            logger.error('Garden execution error:', error);
        });

        // Clean up old orders every hour
        setInterval(() => {
            this.cleanupOldOrders();
        }, 60 * 60 * 1000);
    }

    /**
     * Update order status
     */
    updateOrderStatus(orderId, status) {
        const order = this.activeOrders.get(orderId);
        if (order) {
            order.status = status;
            logger.info(`Updated order ${orderId} status to ${status}`);
        }
    }

    /**
     * Helper to construct Garden order pair string
     */
    constructOrderPair(fromAsset, toAsset) {
        return `${fromAsset.chain}:${fromAsset.atomicSwapAddress}::${toAsset.chain}:${toAsset.atomicSwapAddress}`;
    }

    /**
     * Clean up completed/failed orders (call periodically)
     */
    cleanupOldOrders() {
        const oneHourAgo = Date.now() - 60 * 60 * 1000;
        
        for (const [orderId, order] of this.activeOrders) {
            if ((order.status === 'completed' || order.status === 'failed') && 
                order.createdAt < oneHourAgo) {
                this.activeOrders.delete(orderId);
                logger.info(`Cleaned up order ${orderId}`);
            }
        }
    }
}