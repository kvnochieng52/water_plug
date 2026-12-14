<?php

namespace App\Mail;

use App\Models\Order;
use Illuminate\Bus\Queueable;
use Illuminate\Mail\Mailable;
use Illuminate\Mail\Mailables\Content;
use Illuminate\Mail\Mailables\Envelope;
use Illuminate\Queue\SerializesModels;

class OrderCompletedMail extends Mailable
{
    use Queueable, SerializesModels;

    /** @param string $recipientRole  'consumer' or 'supplier' — toggles the copy. */
    public function __construct(public Order $order, public string $recipientRole = 'supplier')
    {
    }

    public function envelope(): Envelope
    {
        return new Envelope(
            subject: "Order {$this->order->reference} completed",
        );
    }

    public function content(): Content
    {
        return new Content(
            view: 'emails.order_completed',
            with: [
                'order' => $this->order,
                'recipientRole' => $this->recipientRole,
            ],
        );
    }
}
