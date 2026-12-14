<?php

namespace App\Mail;

use App\Models\Order;
use Illuminate\Bus\Queueable;
use Illuminate\Mail\Mailable;
use Illuminate\Mail\Mailables\Content;
use Illuminate\Mail\Mailables\Envelope;
use Illuminate\Queue\SerializesModels;

class OrderCancelledMail extends Mailable
{
    use Queueable, SerializesModels;

    /**
     * @param string $cancelledByRole  'consumer' or 'supplier' — determines the
     *                                 subject / body copy (declined vs cancelled).
     * @param string|null $reason      Optional free-text reason.
     */
    public function __construct(
        public Order $order,
        public string $cancelledByRole = 'consumer',
        public ?string $reason = null,
    ) {
    }

    public function envelope(): Envelope
    {
        $verb = $this->cancelledByRole === 'supplier' ? 'declined' : 'cancelled';
        return new Envelope(
            subject: "Order {$this->order->reference} {$verb}",
        );
    }

    public function content(): Content
    {
        return new Content(
            view: 'emails.order_cancelled',
            with: [
                'order' => $this->order,
                'cancelledByRole' => $this->cancelledByRole,
                'reason' => $this->reason,
            ],
        );
    }
}
